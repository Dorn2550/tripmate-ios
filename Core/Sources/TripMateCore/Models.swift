import Foundation

public struct Member: Codable, Identifiable, Hashable, Sendable {
    public enum Role: String, Codable, Sendable { case owner = "OWNER", member = "MEMBER" }
    public var id: UUID
    /// nil = เพื่อนที่ใส่ชื่อไว้หารเงิน แต่ยังไม่มีบัญชี
    public var userID: UUID?
    public var name: String
    public var email: String
    public var color: String
    public var role: Role

    public init(id: UUID = UUID(), userID: UUID? = nil, name: String, email: String = "", color: String, role: Role = .member) {
        self.id = id; self.userID = userID; self.name = name; self.email = email; self.color = color; self.role = role
    }
}

public struct Activity: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var day: Int
    /// "HH:mm"
    public var time: String
    public var title: String
    public var place: String
    public var note: String

    public init(id: UUID = UUID(), day: Int = 1, time: String = "10:00", title: String = "", place: String = "", note: String = "") {
        self.id = id; self.day = day; self.time = time; self.title = title; self.place = place; self.note = note
    }
}

public struct Bill: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var title: String
    /// สตางค์
    public var amount: Int
    public var payer: UUID
    public var split: [UUID]

    public init(id: UUID = UUID(), title: String, amount: Int, payer: UUID, split: [UUID]) {
        self.id = id; self.title = title; self.amount = amount; self.payer = payer; self.split = split
    }
}

public struct Transfer: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var from: UUID
    public var to: UUID
    public var amount: Int

    public init(id: UUID = UUID(), from: UUID, to: UUID, amount: Int) {
        self.id = id; self.from = from; self.to = to; self.amount = amount
    }
}

public struct Hotel: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var price: Int
    public var votes: [UUID]

    public init(id: UUID = UUID(), name: String, price: Int, votes: [UUID] = []) {
        self.id = id; self.name = name; self.price = price; self.votes = votes
    }
}

public struct TripInfo: Codable, Hashable, Sendable {
    public var name: String
    public var dest: String
    /// "yyyy-MM-dd"
    public var start: String
    public var end: String

    public init(name: String, dest: String, start: String, end: String) {
        self.name = name; self.dest = dest; self.start = start; self.end = end
    }
}

public struct Trip: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var dest: String
    public var start: String
    public var end: String
    public var code: String
    public var members: [Member]
    public var activities: [Activity]
    public var bills: [Bill]
    public var transfers: [Transfer]
    public var hotels: [Hotel]

    public init(
        id: UUID = UUID(), info: TripInfo, code: String, members: [Member], activities: [Activity] = [],
        bills: [Bill] = [], transfers: [Transfer] = [], hotels: [Hotel] = []
    ) {
        self.id = id; name = info.name; dest = info.dest; start = info.start; end = info.end; self.code = code
        self.members = members; self.activities = activities; self.bills = bills; self.transfers = transfers; self.hotels = hotels
    }

    public var info: TripInfo {
        get { TripInfo(name: name, dest: dest, start: start, end: end) }
        set { name = newValue.name; dest = newValue.dest; start = newValue.start; end = newValue.end }
    }
    public func member(_ id: UUID) -> Member? { members.first { $0.id == id } }
    public func me(_ userID: UUID) -> Member? { members.first { $0.userID == userID } }
    public var total: Int { bills.reduce(0) { $0 + $1.amount } }
    /// ถ้าย่อวันทริป กิจกรรมของวันที่เกินมายังต้องเปิดดูได้
    public var dayCount: Int { max(DayMath.count(from: start, to: end), activities.map(\.day).max() ?? 1) }
}

public struct BankAccount: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var bank: String
    public var last4: String
    public var holder: String

    public init(id: UUID = UUID(), bank: String, last4: String, holder: String) {
        self.id = id; self.bank = bank; self.last4 = last4; self.holder = holder
    }
}

public struct Preferences: Codable, Hashable, Sendable {
    public var notifyBill = true
    public var notifySummary = true
    public var hideDebt = false
    public var autoQr = true

    public init() {}

    // ฐานข้อมูลเริ่มที่ {} ค่าไหนไม่มีให้ใช้ค่าเริ่มต้น
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        notifyBill = try c.decodeIfPresent(Bool.self, forKey: .notifyBill) ?? true
        notifySummary = try c.decodeIfPresent(Bool.self, forKey: .notifySummary) ?? true
        hideDebt = try c.decodeIfPresent(Bool.self, forKey: .hideDebt) ?? false
        autoQr = try c.decodeIfPresent(Bool.self, forKey: .autoQr) ?? true
    }
}

public struct Profile: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var email: String
    public var bio: String
    public var color: String
    public var promptPay: String?
    public var banks: [BankAccount]
    public var prefs: Preferences

    public init(id: UUID, name: String, email: String, bio: String = "", color: String = "#FF7A00", promptPay: String? = nil, banks: [BankAccount] = [], prefs: Preferences = .init()) {
        self.id = id; self.name = name; self.email = email; self.bio = bio; self.color = color
        self.promptPay = promptPay; self.banks = banks; self.prefs = prefs
    }
}

/// ข้อมูลทั้งหมดที่ผู้ใช้คนหนึ่งเห็น
public struct Snapshot: Codable, Hashable, Sendable {
    public var me: Profile
    public var trips: [Trip]
    public init(me: Profile, trips: [Trip]) { self.me = me; self.trips = trips }
}

public struct TripPreview: Codable, Hashable, Sendable {
    public struct Seat: Codable, Identifiable, Hashable, Sendable {
        public var id: UUID
        public var name: String
        public init(id: UUID, name: String) { self.id = id; self.name = name }
    }
    public var name: String
    public var dest: String
    public var members: Int
    public var joined: Bool
    /// ชื่อที่เพื่อนใส่ไว้แต่ยังไม่มีเจ้าของ
    public var unclaimed: [Seat]
    public init(name: String, dest: String, members: Int, joined: Bool, unclaimed: [Seat]) {
        self.name = name; self.dest = dest; self.members = members; self.joined = joined; self.unclaimed = unclaimed
    }
}

/// การแก้ไขหนึ่งครั้ง ใช้ทั้งอัปเดตหน้าจอทันทีและส่งขึ้นเซิร์ฟเวอร์
public enum Change: Hashable, Sendable {
    case profile(Profile)
    case editTrip(UUID, TripInfo)
    case deleteTrip(UUID)
    case addMember(trip: UUID, Member)
    case saveActivity(trip: UUID, Activity)
    case deleteActivity(trip: UUID, UUID)
    case saveBill(trip: UUID, Bill)
    case deleteBill(trip: UUID, UUID)
    case addTransfer(trip: UUID, Transfer)
    case deleteTransfer(trip: UUID, UUID)
    case saveHotel(trip: UUID, Hotel)
    case deleteHotel(trip: UUID, UUID)
    case vote(trip: UUID, hotel: UUID, member: UUID, on: Bool)
}

extension Snapshot {
    public mutating func apply(_ change: Change) {
        func edit(_ id: UUID, _ body: (inout Trip) -> Void) {
            if let i = trips.firstIndex(where: { $0.id == id }) { body(&trips[i]) }
        }
        switch change {
        case .profile(let p):
            me = p
            for t in trips.indices { for m in trips[t].members.indices where trips[t].members[m].userID == p.id { trips[t].members[m].name = p.name } }
        case .editTrip(let id, let info): edit(id) { $0.info = info }
        case .deleteTrip(let id): trips.removeAll { $0.id == id }
        case .addMember(let id, let m): edit(id) { $0.members.upsert(m) }
        case .saveActivity(let id, let a): edit(id) { $0.activities.upsert(a) }
        case .deleteActivity(let id, let x): edit(id) { $0.activities.removeAll { $0.id == x } }
        case .saveBill(let id, let b): edit(id) { $0.bills.upsert(b) }
        case .deleteBill(let id, let x): edit(id) { $0.bills.removeAll { $0.id == x } }
        case .addTransfer(let id, let x): edit(id) { $0.transfers.upsert(x) }
        case .deleteTransfer(let id, let x): edit(id) { $0.transfers.removeAll { $0.id == x } }
        case .saveHotel(let id, let h): edit(id) { $0.hotels.upsert(h) }
        case .deleteHotel(let id, let x): edit(id) { $0.hotels.removeAll { $0.id == x } }
        case .vote(let id, let hotel, let member, let on):
            edit(id) { trip in
                guard let i = trip.hotels.firstIndex(where: { $0.id == hotel }) else { return }
                trip.hotels[i].votes.removeAll { $0 == member }
                if on { trip.hotels[i].votes.append(member) }
            }
        }
    }
}

extension Array where Element: Identifiable {
    mutating func upsert(_ item: Element) {
        if let i = firstIndex(where: { $0.id == item.id }) { self[i] = item } else { append(item) }
    }
}
