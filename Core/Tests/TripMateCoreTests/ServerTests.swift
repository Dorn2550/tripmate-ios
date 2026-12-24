import Foundation
import XCTest
@testable import TripMateCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// ทดสอบกับ Supabase จริง รันเมื่อกำหนด TRIPMATE_TEST_URL และ TRIPMATE_TEST_KEY เท่านั้น
/// (ใช้โปรเจกต์ทดลองที่ปิด Confirm email เพราะจะสร้างบัญชีใหม่ทุกครั้ง)
final class ServerTests: XCTestCase {
    final class Memory: SessionStore, @unchecked Sendable {
        let lock = NSLock()
        var value: Session?
        func load() -> Session? { lock.withLock { value } }
        func save(_ s: Session?) { lock.withLock { value = s } }
    }

    func server(_ memory: Memory = Memory()) throws -> SupabaseBackend {
        let env = ProcessInfo.processInfo.environment
        guard let url = env["TRIPMATE_TEST_URL"], let key = env["TRIPMATE_TEST_KEY"], let c = SupabaseConfig(url: url, key: key) else { throw XCTSkip("ไม่ได้ตั้งค่าเซิร์ฟเวอร์ทดสอบ") }
        return SupabaseBackend(config: c, store: memory)
    }

    /// ใช้บัญชีจาก TRIPMATE_TEST_USERS ("อีเมล:รหัสผ่าน,อีเมล:รหัสผ่าน") ถ้ามี ไม่งั้นสมัครใหม่
    @MainActor func user(_ name: String, _ slot: Int) async throws -> AppModel {
        let app = AppModel(server: try server())
        let ready = (ProcessInfo.processInfo.environment["TRIPMATE_TEST_USERS"] ?? "").split(separator: ",").map { $0.split(separator: ":").map(String.init) }
        if ready.count > slot {
            try await app.server!.signIn(email: ready[slot][0], password: ready[slot][1])
        } else {
            let ok = try await app.server!.signUp(name: name, email: "\(UUID().uuidString.lowercased())@example.com", password: "secret-1")
            XCTAssertTrue(ok)
        }
        await app.enter()
        XCTAssertEqual(app.phase, .ready)
        return app
    }

    @MainActor func testTwoPhonesShareATrip() async throws {
        let a = try await user("เอ", 0), b = try await user("บี", 1)
        XCTAssertEqual(a.me?.name, "เอ")
        try await a.createTrip(TripInfo(name: "น่าน", dest: "น่าน", start: "2027-01-01", end: "2027-01-03"))
        let trip = a.trip!, me = a.myMember!
        let friend = Member(name: "บี (จดไว้)", color: "#FF7A00")
        a.send(.addMember(trip: trip.id, friend))
        var bill = Bill(title: "ข้าวซอย", amount: 10_001, payer: me.id, split: [me.id, friend.id])
        a.send(.saveBill(trip: trip.id, bill))
        a.send(.saveActivity(trip: trip.id, Activity(day: 2, time: "08:30", title: "ภูชี้ฟ้า")))
        let hotel = Hotel(name: "ม่อน", price: 120_000)
        a.send(.saveHotel(trip: trip.id, hotel))
        a.send(.vote(trip: trip.id, hotel: hotel.id, member: me.id, on: true))
        await a.flush()
        XCTAssertNotEqual(a.toast, AppError.offline.localizedDescription)

        // B เข้าร่วมโดยรับชื่อที่จดไว้ ได้หนี้ต่อโดยไม่กลายเป็นคนที่สาม
        let preview = try await b.preview(code: trip.code.lowercased())
        XCTAssertEqual(preview.unclaimed.map(\.id), [friend.id])
        try await b.join(code: trip.code, claim: friend.id)
        XCTAssertEqual(b.trip?.members.map(\.name), ["เอ", "บี"])
        XCTAssertEqual(b.trip?.balances().map(\.net), [5000, -5000])
        XCTAssertEqual(b.trip?.activities.first?.time, "08:30")
        XCTAssertEqual(b.trip?.hotels.first?.votes, [me.id])

        // B แก้ A เห็นหลังรีเฟรช พร้อมข้อความแจ้ง
        await a.refresh()
        bill.amount = 20_000
        b.send(.saveBill(trip: trip.id, bill))
        b.send(.vote(trip: trip.id, hotel: hotel.id, member: b.myMember!.id, on: true))
        b.send(.saveBill(trip: trip.id, Bill(title: "แท็กซี่", amount: 500, payer: friend.id, split: [me.id])))
        await b.flush()
        await a.refresh()
        XCTAssertEqual(a.trip?.total, 20_500)
        XCTAssertEqual(a.trip?.hotels.first?.votes.count, 2)
        XCTAssertTrue(a.toast?.contains("แท็กซี่") == true, a.toast ?? "nil")
        XCTAssertEqual(a.trip, b.trip)

        // เคลียร์หนี้
        for t in b.trip!.settlement() { b.send(.addTransfer(trip: trip.id, t)) }
        await b.flush(); await a.refresh()
        XCTAssertTrue(a.trip!.isCleared)
        b.send(.deleteTransfer(trip: trip.id, b.trip!.transfers[0].id))
        b.send(.vote(trip: trip.id, hotel: hotel.id, member: b.myMember!.id, on: false))
        await b.flush(); await a.refresh()
        XCTAssertFalse(a.trip!.isCleared)
        XCTAssertEqual(a.trip?.hotels.first?.votes, [me.id])

        // โปรไฟล์
        var p = b.me!
        p.name = "บีบี"; p.promptPay = "0000000089"; p.prefs.hideDebt = true
        p.banks = [BankAccount(bank: "KBank", last4: "1234", holder: "บี")]
        b.send(.profile(p)); await b.flush(); await b.refresh(); await a.refresh()
        XCTAssertEqual(b.me, p)
        XCTAssertEqual(a.trip?.members.last?.name, "บีบี")

        // ส่งของที่เซิร์ฟเวอร์ไม่รับ หน้าจอต้องกลับเป็นของจริง
        let before = b.trip
        b.send(.saveBill(trip: trip.id, Bill(title: "ผิด", amount: 5, payer: friend.id, split: [UUID()])))
        XCTAssertNotEqual(b.trip, before)
        await b.flush()
        XCTAssertEqual(b.trip, before)

        // A ลบบัญชี B ยังเห็นทริปและบิล
        try await a.deleteAccount()
        XCTAssertEqual(a.phase, .signedOut)
        await b.refresh()
        XCTAssertEqual(b.trip?.total, 20_500)
        XCTAssertEqual(b.myMember?.role, .owner)
        try await b.deleteAccount()
    }

    func testAuthErrorsAndRefresh() async throws {
        let memory = Memory()
        let s = try server(memory)
        let email = "\(UUID().uuidString.lowercased())@example.com"
        _ = try await s.signUp(name: "ซี", email: email, password: "secret-1")
        await XCTAssertThrows("อีเมลนี้มีบัญชีอยู่แล้ว") { _ = try await s.signUp(name: "ซี", email: email, password: "secret-1") }
        await XCTAssertThrows("อีเมลหรือรหัสผ่านไม่ถูกต้อง") { try await s.signIn(email: email, password: "nope-nope") }
        await XCTAssertThrows("ไม่พบทริปจากรหัสนี้ ลองเช็กตัวสะกดอีกครั้ง") { _ = try await s.preview(code: "AAAA") }

        // token หมดอายุ แล้วมีหลายคำขอพร้อมกัน ต้องต่ออายุสำเร็จทุกคำขอ
        var old = memory.load()!
        old.expiresAt = .distantPast
        memory.save(old)
        let again = try server(memory)
        try await withThrowingTaskGroup(of: String.self) { g in
            for _ in 0..<6 { g.addTask { try await again.snapshot().me.name } }
            for try await name in g { XCTAssertEqual(name, "ซี") }
        }
        XCTAssertNotEqual(memory.load()?.refreshToken, old.refreshToken)

        // access token เสียแต่ยังไม่ถึงเวลาหมดอายุ
        var broken = memory.load()!
        broken.accessToken = "x.y.z"
        memory.save(broken)
        let name = try await server(memory).snapshot().me.name
        XCTAssertEqual(name, "ซี")

        // refresh token ใช้ไม่ได้ ต้องออกจากระบบ
        broken.expiresAt = .distantPast; broken.refreshToken = "bad"
        memory.save(broken)
        let dead = try server(memory)
        do { _ = try await dead.snapshot(); XCTFail() } catch { XCTAssertEqual(error as? AppError, .signedOut) }
        XCTAssertNil(memory.load())
    }

    func testPasswordResetWithEmailCode() async throws {
        let env = ProcessInfo.processInfo.environment
        guard let mailbox = env["TRIPMATE_TEST_MAIL"] else { throw XCTSkip("ไม่มีกล่องเมลทดสอบ") }
        let s = try server()
        let email = "\(UUID().uuidString.lowercased())@example.com"
        _ = try await s.signUp(name: "ดี", email: email, password: "secret-1")
        await s.signOut()
        try await s.requestReset(email: email)
        await XCTAssertThrows("รหัสไม่ถูกต้องหรือหมดอายุ") { try await s.verify(email: email, code: "000000", kind: .recovery) }
        let (data, _) = try await URLSession.shared.data(from: URL(string: mailbox + email)!)
        try await s.verify(email: email, code: String(decoding: data, as: UTF8.self), kind: .recovery)
        try await s.setPassword("secret-2")
        await s.signOut()
        try await s.signIn(email: email, password: "secret-2")
        let name = try await s.snapshot().me.name
        XCTAssertEqual(name, "ดี")
    }

    /// บัญชีชั่วคราวที่ฝังรหัสไว้ให้แล้ว TRIPMATE_TEST_RESET = "อีเมล:รหัส" จบแล้วลบบัญชี
    func testResetOnLiveServer() async throws {
        let parts = (ProcessInfo.processInfo.environment["TRIPMATE_TEST_RESET"] ?? "").split(separator: ":").map(String.init)
        guard parts.count == 2 else { throw XCTSkip("ไม่มีบัญชีทดสอบ") }
        let s = try server(), email = parts[0], password = UUID().uuidString
        await XCTAssertThrows("รหัสไม่ถูกต้องหรือหมดอายุ") { try await s.verify(email: email, code: "000000", kind: .recovery) }
        try await s.verify(email: email, code: parts[1], kind: .recovery)
        try await s.setPassword(password)
        await s.signOut()
        await XCTAssertThrows("รหัสไม่ถูกต้องหรือหมดอายุ") { try await s.verify(email: email, code: parts[1], kind: .recovery) }
        try await s.signIn(email: email, password: password)
        let name = try await s.snapshot().me.name
        XCTAssertEqual(name, "ดี")
        try await s.deleteAccount()
    }

    /// บัญชีชั่วคราวที่ยังไม่ยืนยันอีเมล TRIPMATE_TEST_UNCONFIRMED = "อีเมล:รหัสผ่าน:รหัส" จบแล้วลบบัญชี
    func testConfirmOnLiveServer() async throws {
        let parts = (ProcessInfo.processInfo.environment["TRIPMATE_TEST_UNCONFIRMED"] ?? "").split(separator: ":").map(String.init)
        guard parts.count == 3 else { throw XCTSkip("ไม่มีบัญชีทดสอบ") }
        let s = try server(), email = parts[0]
        await XCTAssertThrows("ยังไม่ได้ยืนยันอีเมล") { try await s.signIn(email: email, password: parts[1]) }
        await XCTAssertThrows("รหัสไม่ถูกต้องหรือหมดอายุ") { try await s.verify(email: email, code: "000000", kind: .signup) }
        try await s.verify(email: email, code: parts[2], kind: .signup)
        await s.signOut()
        try await s.signIn(email: email, password: parts[1])
        let name = try await s.snapshot().me.name
        XCTAssertEqual(name, "อี")
        try await s.deleteAccount()
    }

    /// โปรเจกต์ที่เปิด Confirm email
    func testSignUpWithEmailCode() async throws {
        let env = ProcessInfo.processInfo.environment
        guard let mailbox = env["TRIPMATE_TEST_MAIL"], env["TRIPMATE_TEST_CONFIRM"] != nil else { throw XCTSkip("ใช้กับโปรเจกต์ที่เปิด Confirm email") }
        let s = try server()
        let email = "\(UUID().uuidString.lowercased())@example.com"
        let ready = try await s.signUp(name: "อี", email: email, password: "secret-1")
        XCTAssertFalse(ready)
        await XCTAssertThrows("ยังไม่ได้ยืนยันอีเมล") { try await s.signIn(email: email, password: "secret-1") }
        let (data, _) = try await URLSession.shared.data(from: URL(string: mailbox + email)!)
        try await s.verify(email: email, code: String(decoding: data, as: UTF8.self), kind: .signup)
        let name = try await s.snapshot().me.name
        XCTAssertEqual(name, "อี")
        await XCTAssertThrows("อีเมลนี้มีบัญชีอยู่แล้ว") { _ = try await s.signUp(name: "อี", email: email, password: "secret-1") }
    }

    func testOffline() async throws {
        let m = Memory()
        m.save(Session(accessToken: "a", refreshToken: "b", expiresAt: .distantPast))
        let s = SupabaseBackend(config: SupabaseConfig(url: "http://127.0.0.1:1", key: "k")!, store: m)
        do { _ = try await s.snapshot(); XCTFail() } catch { XCTAssertEqual(error as? AppError, .offline) }
        XCTAssertNotNil(m.load(), "เน็ตหลุดต้องไม่ทำให้ออกจากระบบ")
    }
}

func XCTAssertThrows(_ message: String, _ body: () async throws -> Void, line: UInt = #line) async {
    do { try await body(); XCTFail("ควรเกิดข้อผิดพลาด", line: line) } catch { XCTAssertEqual(error.localizedDescription, message, line: line) }
}
