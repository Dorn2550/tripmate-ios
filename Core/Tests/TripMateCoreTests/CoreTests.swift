import Foundation
import XCTest
@testable import TripMateCore

final class CoreTests: XCTestCase {
    func testMoneyText() {
        XCTAssertEqual(Money.baht(830_050), "฿8,300.50")
        XCTAssertEqual(Money.baht(-5), "-฿0.05")
        XCTAssertEqual(Money.baht(123_456_789, sign: true), "+฿1,234,567.89")
        XCTAssertEqual(Money.plain(-350_050), "-3500.50")
        XCTAssertEqual(Money.parse("3,500.5"), 350_050)
        XCTAssertEqual(Money.parse("1.15"), 115)
        for bad in ["", "0", "-5", "1.234", "1.", "abc", "1e5", "๑๐", "1.2.3"] { XCTAssertNil(Money.parse(bad), bad) }
    }

    func testOsakaMatchesDesign() {
        let trip = Demo.osaka
        XCTAssertEqual(trip.balances().map(\.share), [207_513, 207_513, 207_512, 207_512])
        XCTAssertEqual(trip.balances().map(\.net), [272_487, 142_537, -207_512, -207_512])
        let id = trip.members.map(\.id)
        let plan = trip.settlement()
        XCTAssertEqual(plan.map(\.amount), [207_512, 142_537, 64_975])
        XCTAssertEqual(plan.map(\.from), [id[2], id[3], id[3]])
        XCTAssertEqual(plan.map(\.to), [id[0], id[1], id[0]])
        XCTAssertTrue(Demo.khaoyai.isCleared && Demo.hatyai.isCleared && !trip.isCleared)
    }

    func testGreedyAlwaysClears() {
        var g = SystemRandomNumberGenerator()
        for _ in 0..<1000 {
            let m = (0..<Int.random(in: 2...9, using: &g)).map { Member(name: "m\($0)", color: "#000000") }
            var t = Trip(info: TripInfo(name: "t", dest: "d", start: "2027-01-01", end: "2027-01-02"), code: "X", members: m)
            t.bills = (0..<Int.random(in: 1...12)).map { _ in
                Bill(title: "b", amount: .random(in: 1...1_000_000), payer: m.randomElement()!.id, split: Array(m.shuffled().prefix(.random(in: 1...m.count))).map(\.id))
            }
            XCTAssertEqual(t.balances().reduce(0) { $0 + $1.share }, t.total)
            let plan = t.settlement()
            XCTAssertLessThan(plan.count, m.count)
            t.transfers = plan
            XCTAssertTrue(t.isCleared)
        }
    }

    func testPromptPay() {
        // ค่าอ้างอิงจากไลบรารี promptpay-qr
        XCTAssertEqual(PromptPay.payload("0000000000", satang: 422), "00020101021229370016A000000677010111011300660000000005802TH530376454044.226304E469")
        XCTAssertEqual(PromptPay.clean("000-000-0089"), "0000000089")
        XCTAssertNil(PromptPay.clean("12345"))
        XCTAssertEqual(PromptPay.mask("0812345689"), "08X-XXX-XX89")
    }

    func testDatesAndNames() {
        XCTAssertEqual(DayMath.count(from: "2026-11-10", to: "2026-11-15"), 6)
        XCTAssertEqual(DayMath.count(from: "2027-02-27", to: "2027-03-01"), 3)
        for zone in ["Asia/Bangkok", "America/Los_Angeles", "Pacific/Auckland"] {
            let z = TimeZone(identifier: zone)!
            XCTAssertEqual(DayMath.iso(DayMath.date("2026-11-10", timeZone: z), timeZone: z), "2026-11-10")
        }
        XCTAssertEqual(DayMath.monthYear("2026-11-10"), "พ.ย. 2026")
        XCTAssertEqual(Name.initial("เมย์"), "ม")
        XCTAssertEqual(Name.short("ดรณ์ (Dorn)"), "ดรณ์")
        XCTAssertEqual(Name.monogram("ดรณ์ (Dorn)"), "DR")
        XCTAssertTrue("a@b.co".isEmail)
        for bad in ["a", "a@b", "a @b.co", "@b.co", "a@b."] { XCTAssertFalse(bad.isEmail, bad) }
    }

    func testCSVIsSafe() {
        XCTAssertEqual(CSV.cell("=1+1"), "\"'=1+1\"")
        XCTAssertEqual(CSV.cell("a\"b"), "\"a\"\"b\"")
        XCTAssertTrue(CSV.export([Demo.osaka]).contains(",8300.50") == false)
        XCTAssertTrue(CSV.export([Demo.osaka]).contains(",4800.00,"))
    }

    func testPrefsFromEmptyObject() throws {
        XCTAssertEqual(try JSONDecoder().decode(Preferences.self, from: Data("{}".utf8)), Preferences())
    }

    @MainActor func testDemoFlow() async throws {
        let app = AppModel(server: nil)
        await app.launch()
        XCTAssertEqual(app.phase, .signedOut)
        await app.enterDemo()
        XCTAssertEqual(app.trip?.code, "OSAKA26")
        XCTAssertEqual(Set(app.trips.flatMap(\.members).map(\.userID)).count, 5)
        let p = try await app.preview(code: "cnx2026")
        XCTAssertFalse(p.joined)
        try await app.join(code: "cnx2026", claim: nil)
        XCTAssertEqual(app.trip?.code, "CNX2026")
        XCTAssertNotNil(app.myMember)
        try await app.createTrip(TripInfo(name: "ใหม่", dest: "น่าน", start: "2027-01-01", end: "2027-01-02"))
        XCTAssertEqual(app.trip?.name, "ใหม่")
        app.send(.deleteTrip(app.trip!.id))
        await app.flush()
        await app.refresh()
        XCTAssertEqual(app.trips.count, 4)
        await app.signOut()
        XCTAssertEqual(app.phase, .signedOut)
    }
}
