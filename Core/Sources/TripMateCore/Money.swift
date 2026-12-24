import Foundation

/// เงินทุกจำนวนเป็น "สตางค์" (Int) เพื่อไม่ให้ทศนิยมคลาดเคลื่อน
public enum Money {
    /// 830050 -> "฿8,300.50"
    public static func baht(_ satang: Int, sign: Bool = false) -> String {
        let abs = satang.magnitude
        var whole = "", digits = String(abs / 100)
        while digits.count > 3 {
            whole = "," + digits.suffix(3) + whole
            digits.removeLast(3)
        }
        let frac = abs % 100
        let prefix = satang < 0 ? "-" : sign && satang > 0 ? "+" : ""
        return "\(prefix)฿\(digits)\(whole).\(frac < 10 ? "0" : "")\(frac)"
    }

    /// ใส่ในช่องกรอก: 350050 -> "3500.50"
    public static func plain(_ satang: Int) -> String {
        String(baht(satang).filter { $0 != "," && $0 != "฿" })
    }

    /// "3,500.5" -> 350050, nil ถ้าใช้ไม่ได้
    public static func parse(_ text: String) -> Int? {
        let clean = text.filter { !$0.isWhitespace && $0 != "," && $0 != "฿" }
        let parts = clean.split(separator: ".", omittingEmptySubsequences: false)
        let isDigits = { (s: Substring) in s.allSatisfy { $0.isASCII && $0.isNumber } }
        guard (1...2).contains(parts.count), (1...9).contains(parts[0].count), parts.allSatisfy(isDigits),
              let whole = Int(parts[0]) else { return nil }
        var satang = 0
        if parts.count == 2 {
            guard (1...2).contains(parts[1].count), let f = Int(parts[1]) else { return nil }
            satang = parts[1].count == 1 ? f * 10 : f
        }
        let value = whole * 100 + satang
        return value > 0 ? value : nil
    }

    /// หารเท่ากัน เศษสตางค์แจกทีละ 1 ตามลำดับ ผลรวมจึงเท่ายอดบิลเสมอ
    public static func split(_ amount: Int, into n: Int) -> [Int] {
        guard n > 0 else { return [] }
        return (0..<n).map { amount / n + ($0 < amount % n ? 1 : 0) }
    }
}

public struct Balance: Identifiable, Hashable, Sendable {
    public var id: UUID
    public var paid = 0
    public var share = 0
    /// บวก = รอรับคืน, ลบ = ต้องโอนออก
    public var net = 0
    public init(id: UUID) { self.id = id }
}

extension Trip {
    public func balances() -> [Balance] {
        var rows = members.map { Balance(id: $0.id) }
        let index = Dictionary(uniqueKeysWithValues: members.enumerated().map { ($1.id, $0) })
        for bill in bills {
            if let p = index[bill.payer] { rows[p].paid += bill.amount }
            // เรียงตามลำดับสมาชิกเสมอ ทุกเครื่องจะได้เศษสตางค์ตรงกัน
            let people = members.indices.filter { bill.split.contains(members[$0].id) }
            for (i, part) in zip(people, Money.split(bill.amount, into: people.count)) { rows[i].share += part }
        }
        for i in rows.indices { rows[i].net = rows[i].paid - rows[i].share }
        for t in transfers {
            if let i = index[t.from] { rows[i].net += t.amount }
            if let i = index[t.to] { rows[i].net -= t.amount }
        }
        return rows
    }

    /// Greedy: จับคู่ลูกหนี้สูงสุดกับเจ้าหนี้สูงสุดไปเรื่อย ๆ โอนไม่เกิน (จำนวนคน - 1) ครั้ง
    public func settlement() -> [Transfer] {
        var net = balances()
        var plan: [Transfer] = []
        while let d = net.indices.min(by: { net[$0].net < net[$1].net }),
              // ยอดเท่ากันให้เลือกคนที่อยู่ก่อน ทุกเครื่องจะได้แผนเดียวกัน
              let c = net.indices.reversed().max(by: { net[$0].net < net[$1].net }),
              net[d].net < 0, net[c].net > 0 {
            let amount = min(-net[d].net, net[c].net)
            net[d].net += amount
            net[c].net -= amount
            plan.append(Transfer(from: net[d].id, to: net[c].id, amount: amount))
        }
        return plan
    }

    public var isCleared: Bool { !bills.isEmpty && balances().allSatisfy { $0.net == 0 } }
}

public enum CSV {
    /// ใส่ ' นำหน้าข้อความที่ขึ้นต้นด้วยเครื่องหมายสูตร ไม่ให้ Excel รันเป็นสูตร
    static func cell(_ text: String) -> String {
        let safe = text.first.map { "=+-@\t\r".contains($0) } == true ? "'" + text : text
        return "\"" + safe.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    public static func export(_ trips: [Trip]) -> String {
        var lines = [["ทริป", "ประเภท", "รายการ", "จำนวนเงิน (บาท)", "ผู้จ่าย", "ผู้หาร / ผู้รับ"].map(cell).joined(separator: ",")]
        for t in trips {
            func name(_ id: UUID) -> String { t.member(id)?.name ?? "-" }
            func add(_ kind: String, _ title: String, _ amount: Int, _ who: String, _ others: String) {
                lines.append([cell(t.name), cell(kind), cell(title), Money.plain(amount), cell(who), cell(others)].joined(separator: ","))
            }
            for b in t.bills { add("บิล", b.title, b.amount, name(b.payer), b.split.map(name).joined(separator: ", ")) }
            for x in t.transfers { add("โอนคืน", "", x.amount, name(x.from), name(x.to)) }
            for r in t.balances() { add("ยอดสุทธิ", "", r.net, name(r.id), "") }
        }
        return "\u{FEFF}" + lines.joined(separator: "\r\n")
    }
}
