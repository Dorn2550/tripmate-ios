import Foundation

/// ข้อความใน QR พร้อมเพย์ตามมาตรฐาน EMVCo
public enum PromptPay {
    /// รับเบอร์มือถือ 10 หลัก หรือเลขบัตรประชาชน 13 หลัก คืนตัวเลขล้วน
    public static func clean(_ text: String) -> String? {
        let n = text.filter { !$0.isWhitespace && $0 != "-" }
        guard n.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        return n.count == 13 || (n.count == 10 && n.hasPrefix("0")) ? n : nil
    }

    /// 0812345689 -> 08X-XXX-XX89
    public static func mask(_ n: String) -> String {
        n.count == 10 ? "\(n.prefix(2))X-XXX-XX\(n.suffix(2))" : "X-XXXX-XXXXX-\(n.suffix(3).prefix(2))-\(n.suffix(1))"
    }

    public static func payload(_ number: String, satang: Int = 0) -> String {
        func field(_ id: String, _ value: String) -> String { id + (value.count < 10 ? "0" : "") + "\(value.count)" + value }
        let account = number.count == 10 ? field("01", "0066" + number.dropFirst()) : field("02", number)
        var body = field("00", "01") + field("01", satang > 0 ? "12" : "11")
        body += field("29", field("00", "A000000677010111") + account) + field("58", "TH") + field("53", "764")
        if satang > 0 { body += field("54", Money.plain(satang)) }
        body += "6304"
        return body + crc16(body)
    }

    static func crc16(_ text: String) -> String {
        var crc: UInt16 = 0xFFFF
        for byte in text.utf8 {
            crc ^= UInt16(byte) << 8
            for _ in 0..<8 { crc = crc & 0x8000 != 0 ? (crc << 1) ^ 0x1021 : crc << 1 }
        }
        let hex = String(crc, radix: 16, uppercase: true)
        return String(repeating: "0", count: 4 - hex.count) + hex
    }
}
