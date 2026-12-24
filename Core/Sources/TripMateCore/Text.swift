import Foundation

public enum DayMath {
    // ใช้ปฏิทินสากลและเวลา UTC เสมอ ไม่ขึ้นกับว่าเครื่องตั้งเป็น พ.ศ. หรืออยู่โซนเวลาไหน
    static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 0)!
        return c
    }()

    static func parts(_ iso: String) -> [Int] { iso.split(separator: "-").compactMap { Int($0) } }

    static func utc(_ iso: String) -> Date? {
        let p = parts(iso)
        guard p.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2]))
    }

    public static func count(from start: String, to end: String) -> Int {
        guard let a = utc(start), let b = utc(end) else { return 1 }
        return max(1, (calendar.dateComponents([.day], from: a, to: b).day ?? 0) + 1)
    }

    /// วันที่จาก DatePicker (เวลาท้องถิ่น) -> "yyyy-MM-dd"
    public static func iso(_ date: Date, timeZone: TimeZone = .current) -> String {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = timeZone
        let p = c.dateComponents([.year, .month, .day], from: date)
        return [pad(p.year!, 4), pad(p.month!, 2), pad(p.day!, 2)].joined(separator: "-")
    }

    public static func date(_ iso: String, timeZone: TimeZone = .current) -> Date {
        let p = parts(iso)
        guard p.count == 3 else { return Date() }
        var c = Calendar(identifier: .gregorian)
        c.timeZone = timeZone
        return c.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12)) ?? Date()
    }

    static let months = ["ม.ค.", "ก.พ.", "มี.ค.", "เม.ย.", "พ.ค.", "มิ.ย.", "ก.ค.", "ส.ค.", "ก.ย.", "ต.ค.", "พ.ย.", "ธ.ค."]
    public static func monthYear(_ iso: String) -> String {
        let p = parts(iso)
        return p.count == 3 && (1...12).contains(p[1]) ? "\(months[p[1] - 1]) \(p[0])" : iso
    }

    static func pad(_ n: Int, _ width: Int) -> String {
        let s = String(n)
        return String(repeating: "0", count: max(0, width - s.count)) + s
    }

    /// "18:05" จากชั่วโมงและนาที
    public static func time(_ hour: Int, _ minute: Int) -> String { pad(hour, 2) + ":" + pad(minute, 2) }
}

public enum Name {
    /// "ดรณ์ (Dorn)" -> "ดรณ์"
    public static func short(_ name: String) -> String {
        guard let i = name.lastIndex(of: "("), name.hasSuffix(")") else { return name }
        let s = name[..<i].trimmingCharacters(in: .whitespaces)
        return s.isEmpty ? name : s
    }

    /// อักษรตัวแรก ข้ามสระหน้าไทย เช่น "เมย์" -> "ม"
    public static func initial(_ name: String) -> String {
        for s in name.unicodeScalars where (0x0E01...0x0E2E).contains(s.value) || (s.isASCII && CharacterSet.alphanumerics.contains(s)) {
            return String(s).uppercased()
        }
        return "?"
    }

    /// ตัวย่อบนรูปโปรไฟล์: "ดรณ์ (Dorn)" -> "DR"
    public static func monogram(_ name: String) -> String {
        var nick = name
        if name.hasSuffix(")"), let i = name.lastIndex(of: "(") { nick = String(name[name.index(after: i)...].dropLast()) }
        let first = initial(nick)
        guard !nick.isEmpty, nick.allSatisfy({ $0.isASCII && $0.isLetter }) else { return first }
        return first + (nick.dropFirst().first { !"aeiouAEIOU".contains($0) }.map { $0.uppercased() } ?? "")
    }
}

extension String {
    public var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    public var isEmail: Bool {
        let p = split(separator: "@", omittingEmptySubsequences: false)
        return p.count == 2 && !p[0].isEmpty && p[1].contains(".") && !p[1].hasPrefix(".") && !p[1].hasSuffix(".") && !contains(where: \.isWhitespace)
    }
}
