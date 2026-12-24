import Foundation
import Observation

/// สถานะทั้งหมดของแอป หน้าจออ่านจากที่นี่และสั่งงานผ่านที่นี่
@MainActor @Observable
public final class AppModel {
    public enum Phase: Equatable, Sendable { case launching, launchFailed, signedOut, ready }

    public private(set) var phase: Phase = .launching
    public private(set) var data: Snapshot?
    public private(set) var selectedTripID: UUID?
    public private(set) var isDemo = false
    public private(set) var toast: String?
    /// รหัสเชิญที่ใส่จากหน้าแรกหรือลิงก์ รอเปิดหลังเข้าสู่ระบบ
    public var pendingInvite: String?

    /// nil = ยังไม่ได้ตั้งค่าเซิร์ฟเวอร์ ใช้ได้เฉพาะ Guest Mode
    public let server: SupabaseBackend?
    private var backend: (any Backend)?
    private let remember: @MainActor (UUID?) -> Void
    private var queue: Task<Void, Never>?
    private var pending = 0
    private var revision = 0
    private var toastTask: Task<Void, Never>?

    public init(server: SupabaseBackend?, lastTrip: UUID? = nil, rememberTrip: @escaping @MainActor (UUID?) -> Void = { _ in }) {
        self.server = server
        selectedTripID = lastTrip
        remember = rememberTrip
    }

    public var me: Profile? { data?.me }
    public var trips: [Trip] { data?.trips ?? [] }
    public var trip: Trip? { trips.first { $0.id == selectedTripID } ?? trips.first }
    public var myMember: Member? { me.flatMap { trip?.me($0.id) } }

    // MARK: เข้าออก

    public func launch() async {
        guard let server, await server.isSignedIn else { phase = .signedOut; return }
        phase = .launching
        backend = server
        await openSession()
    }

    /// เรียกหลัง signIn / signUp / verify สำเร็จ
    public func enter() async {
        backend = server
        isDemo = false
        await openSession()
    }

    public func enterDemo() async {
        backend = DemoBackend()
        isDemo = true
        await openSession()
    }

    private func openSession() async {
        guard let backend else { return }
        do {
            data = try await backend.snapshot()
            phase = .ready
        } catch AppError.signedOut { leave() } catch {
            phase = .launchFailed
        }
    }

    public func signOut() async {
        let wasDemo = isDemo
        await queue?.value // ส่งงานที่ค้างให้จบก่อน
        leave()
        if !wasDemo { await server?.signOut() }
    }

    public func deleteAccount() async throws {
        try await server?.deleteAccount()
        leave()
    }

    private func leave() {
        revision += 1
        backend = nil
        data = nil
        isDemo = false
        select(nil)
        phase = .signedOut
    }

    public func select(_ id: UUID?) {
        selectedTripID = id
        remember(id)
    }

    // MARK: แก้ไขข้อมูล

    /// แสดงผลทันที แล้วส่งขึ้นเซิร์ฟเวอร์ตามลำดับ ถ้าส่งไม่ผ่านจะดึงของจริงกลับมา
    public func send(_ change: Change, say message: String? = nil) {
        guard let backend, data != nil else { return }
        data?.apply(change)
        revision += 1
        pending += 1
        if let message { say(message) }
        let previous = queue
        queue = Task {
            await previous?.value
            do { try await backend.send(change) } catch AppError.signedOut { pending -= 1; expire(); return } catch {
                pending -= 1
                say(error.localizedDescription)
                await refresh(quiet: true)
                return
            }
            pending -= 1
        }
    }

    /// รอจนส่งครบทุกงาน
    public func flush() async { await queue?.value }

    public func createTrip(_ info: TripInfo) async throws {
        guard let backend else { return }
        try await switchTo(try await backend.createTrip(info))
        say("สร้างทริปแล้ว")
    }

    public func preview(code: String) async throws -> TripPreview {
        guard let backend else { throw AppError.signedOut }
        return try await backend.preview(code: code)
    }

    public func join(code: String, claim: UUID?) async throws {
        guard let backend else { return }
        try await switchTo(try await backend.join(code: code, claim: claim))
        say("เข้าร่วมทริปแล้ว")
    }

    private func switchTo(_ id: UUID) async throws {
        select(id)
        await flush()
        if let backend { data = try await backend.snapshot(); revision += 1 }
    }

    // MARK: ซิงก์

    /// ดึงของใหม่จากเซิร์ฟเวอร์ ข้ามไปถ้ามีงานที่ยังส่งไม่เสร็จ จะได้ไม่ทับของที่เพิ่งแก้
    public func refresh(quiet: Bool = false) async {
        guard let backend, pending == 0, phase == .ready else { return }
        let at = revision
        do {
            let fresh = try await backend.snapshot()
            guard at == revision, phase == .ready, fresh != data else { return }
            let news = news(in: fresh)
            data = fresh
            if let news { say(news) }
        } catch AppError.signedOut { expire() } catch is CancellationError {} catch {
            if !quiet { say(error.localizedDescription) }
        }
    }

    /// เรียกซ้ำระหว่างที่แอปเปิดอยู่
    public func poll(every seconds: Double = 5) async {
        guard !isDemo else { return }
        while !Task.isCancelled {
            await refresh(quiet: true)
            try? await Task.sleep(for: .seconds(seconds))
        }
    }

    private func expire() {
        guard phase == .ready else { return }
        leave()
        say(AppError.signedOut.localizedDescription)
    }

    private func news(in fresh: Snapshot) -> String? {
        guard let old = data else { return nil }
        for t in fresh.trips {
            guard let before = old.trips.first(where: { $0.id == t.id }) else { continue }
            if fresh.me.prefs.notifyBill, let b = t.bills.first(where: { b in !before.bills.contains { $0.id == b.id } }) {
                return "บิลใหม่ใน \(t.name): \(b.title) \(Money.baht(b.amount))"
            }
            if fresh.me.prefs.notifySummary, let x = t.transfers.first(where: { x in !before.transfers.contains { $0.id == x.id } }) {
                let name = { (id: UUID) in t.member(id).map { Name.short($0.name) } ?? "-" }
                return "\(name(x.from)) โอนให้ \(name(x.to)) \(Money.baht(x.amount)) แล้ว"
            }
        }
        return nil
    }

    public func say(_ text: String) {
        toast = text
        toastTask?.cancel()
        toastTask = Task {
            try? await Task.sleep(for: .seconds(2.8))
            if !Task.isCancelled { toast = nil }
        }
    }

    public func shareText(_ trip: Trip) -> String {
        var lines = ["ชวนไปทริป \(trip.name) (\(trip.dest))", "\(trip.start) → \(trip.end)", "ใส่รหัสเชิญ \(trip.code) ในแอป TripMate"]
        if let me, !me.prefs.hideDebt, !trip.bills.isEmpty, let row = trip.balances().first(where: { $0.id == trip.me(me.id)?.id }) {
            lines.append("ค่าใช้จ่ายรวม \(Money.baht(trip.total)) ยอดสุทธิของฉัน \(Money.baht(row.net, sign: true))")
        }
        return lines.joined(separator: "\n")
    }
}
