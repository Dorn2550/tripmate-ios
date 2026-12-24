import Foundation

/// ที่เก็บข้อมูล: SupabaseBackend (ออนไลน์) หรือ DemoBackend (ในเครื่อง)
public protocol Backend: Sendable {
    func snapshot() async throws -> Snapshot
    func send(_ change: Change) async throws
    func createTrip(_ info: TripInfo) async throws -> UUID
    func preview(code: String) async throws -> TripPreview
    func join(code: String, claim: UUID?) async throws -> UUID
}

public enum AppError: LocalizedError, Equatable, Sendable {
    case offline
    case signedOut
    case message(String)

    public var errorDescription: String? {
        switch self {
        case .offline: "ต่ออินเทอร์เน็ตไม่ได้ ลองใหม่อีกครั้ง"
        case .signedOut: "เซสชันหมดอายุ เข้าสู่ระบบอีกครั้ง"
        case .message(let text): text
        }
    }
}

/// ทริปตัวอย่างสำหรับ Guest Mode อยู่ในหน่วยความจำ ปิดแอปแล้วเริ่มใหม่
public actor DemoBackend: Backend {
    private var data: Snapshot
    private var catalog: [Trip]

    public init() {
        data = Demo.snapshot
        catalog = [Demo.chiangmai]
    }

    public func snapshot() -> Snapshot { data }
    public func send(_ change: Change) { data.apply(change) }

    public func createTrip(_ info: TripInfo) -> UUID {
        let letters = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
        let code = String((0..<8).map { _ in letters.randomElement()! })
        let owner = Member(userID: data.me.id, name: data.me.name, email: data.me.email, color: "#3A7BD5", role: .owner)
        let trip = Trip(info: info, code: code, members: [owner])
        data.trips.insert(trip, at: 0)
        return trip.id
    }

    private func find(_ code: String) throws -> Trip {
        guard let trip = (data.trips + catalog).first(where: { $0.code == code.trimmed.uppercased() }) else {
            throw AppError.message("ไม่พบทริปจากรหัสนี้ (โหมดตัวอย่างลอง CNX2026)")
        }
        return trip
    }

    public func preview(code: String) throws -> TripPreview {
        let t = try find(code)
        return TripPreview(
            name: t.name, dest: t.dest, members: t.members.count, joined: t.me(data.me.id) != nil,
            unclaimed: t.members.filter { $0.userID == nil }.map { .init(id: $0.id, name: $0.name) })
    }

    public func join(code: String, claim: UUID?) throws -> UUID {
        var t = try find(code)
        if t.me(data.me.id) != nil { return t.id }
        if let i = t.members.firstIndex(where: { $0.id == claim }) {
            t.members[i].userID = data.me.id
            t.members[i].name = data.me.name
            t.members[i].email = data.me.email
        } else {
            t.members.append(Member(userID: data.me.id, name: data.me.name, email: data.me.email, color: "#D4537E"))
        }
        catalog.removeAll { $0.id == t.id }
        data.trips.insert(t, at: 0)
        return t.id
    }
}

public enum Demo {
    static let dorn = UUID(uuidString: "00000000-0000-0000-0000-0000000000D0")!

    // เพื่อนคนเดียวกันต้องเป็น id เดียวกันทุกทริป ไม่งั้นนับซ้ำ
    private static let all: [String: (String, String, UUID)] = [
        "dorn": ("ดรณ์ (Dorn)", "#3A7BD5", dorn), "ninja": ("นินจา (Ninja)", "#FF7A00", UUID()),
        "pj": ("พีเจ (PJ)", "#14AE5C", UUID()), "fah": ("ฟ้า (Fah)", "#40C0E7", UUID()), "mint": ("มิ้นท์ (Mint)", "#D4537E", UUID()),
    ]

    static func team(_ names: [String]) -> [Member] {
        names.enumerated().map { i, key in
            let p = all[key]!
            return Member(userID: p.2, name: p.0, email: "\(key)@tripmate.app", color: p.1, role: i == 0 ? .owner : .member)
        }
    }

    public static var snapshot: Snapshot {
        let me = Profile(
            id: dorn, name: "ดรณ์ (Dorn)", email: "dorn@tripmate.app", bio: "สายลุยญี่ปุ่น & แพลนทริปเป๊ะทุกสตางค์",
            banks: [BankAccount(bank: "KBank", last4: "4821", holder: "ดรณ์ ร.")])
        return Snapshot(me: me, trips: [osaka, khaoyai, hatyai])
    }

    static var osaka: Trip {
        let m = team(["dorn", "ninja", "pj", "fah"])
        let id = m.map(\.id)
        return Trip(
            info: TripInfo(name: "Osaka & Kyoto 2026", dest: "โอซาก้า - เกียวโต, ญี่ปุ่น", start: "2026-11-10", end: "2026-11-15"),
            code: "OSAKA26", members: m,
            activities: [
                Activity(day: 1, time: "09:30", title: "ถึงสนามบินคันไซ (KIX) & รับบัตรรถไฟ", place: "Kansai International Airport", note: "รับบัตร Haruka Express + ICOCA ที่เคาน์เตอร์ JR"),
                Activity(day: 1, time: "18:00", title: "เดินเล่นย่านโดทงโบริ & ทานปิ้งย่าง", place: "Dotonbori, Namba", note: "ถ่ายรูปป้ายกูลิโกะและแวะร้านทาโกะยากิ"),
                Activity(day: 2, time: "08:00", title: "ศาลเจ้าฟูชิมิอินาริ (เสาโทริอิพันต้น)", place: "Fushimi Inari Taisha, Kyoto", note: "ออกเดินทางเช้าก่อนทัวร์ลง"),
                Activity(day: 3, time: "10:30", title: "ปราสาทโอซาก้า & ตลาดคุโรมง", place: "Osaka Castle Park", note: "แวะทานซาชิมิสดๆ มื้อเที่ยง"),
            ],
            bills: [
                Bill(title: "ตั๋วรถไฟ Haruka Express (4 ที่นั่ง)", amount: 480_000, payer: id[0], split: id),
                Bill(title: "มื้อเย็นเนื้อย่าง Yakiniku Dotonbori", amount: 350_050, payer: id[1], split: id),
            ],
            hotels: [
                Hotel(name: "Cross Hotel Osaka (ใกล้ป้ายกูลิโกะ)", price: 420_000, votes: [id[0], id[1], id[3]]),
                Hotel(name: "Hotel Gracery Osaka Namba", price: 365_000, votes: [id[2]]),
            ])
    }

    static var khaoyai: Trip {
        let m = team(["ninja", "dorn", "pj", "fah", "mint"])
        return Trip(
            info: TripInfo(name: "Khao Yai Weekend", dest: "เขาใหญ่, นครราชสีมา", start: "2026-09-12", end: "2026-09-13"),
            code: "KYAI26", members: m,
            bills: [Bill(title: "บ้านพักพูลวิลล่า", amount: 750_000, payer: m[0].id, split: m.map(\.id))],
            transfers: m.dropFirst().map { Transfer(from: $0.id, to: m[0].id, amount: 150_000) })
    }

    static var hatyai: Trip {
        let m = team(["dorn", "pj", "mint"])
        return Trip(
            info: TripInfo(name: "Hat Yai Food Trip", dest: "หาดใหญ่, สงขลา", start: "2026-06-05", end: "2026-06-07"),
            code: "HYAI26", members: m,
            bills: [Bill(title: "ติ่มซำ & ชาบู", amount: 186_000, payer: m[0].id, split: m.map(\.id))],
            transfers: m.dropFirst().map { Transfer(from: $0.id, to: m[0].id, amount: 62_000) })
    }

    static var chiangmai: Trip {
        Trip(
            info: TripInfo(name: "เชียงใหม่ 3 วัน 2 คืน", dest: "เชียงใหม่", start: "2027-01-15", end: "2027-01-17"),
            code: "CNX2026", members: team(["mint", "ninja"]),
            activities: [Activity(day: 1, time: "16:00", title: "ไหว้พระธาตุดอยสุเทพ", place: "วัดพระธาตุดอยสุเทพ")])
    }
}
