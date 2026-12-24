import XCTest

/// กดใช้แอปเหมือนผู้ใช้จริง และถ่ายภาพทุกหน้า
final class TourTests: XCTestCase {
    let app = XCUIApplication()
    var shots = 0

    override func setUp() {
        continueAfterFailure = false
        app.launch()
    }

    func shot(_ name: String) {
        usleep(700_000)
        shots += 1
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = String(format: "%02d-", shots) + name
        a.lifetime = .keepAlways
        add(a)
    }

    func button(_ text: String) -> XCUIElement { app.buttons.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch }

    func tap(_ text: String, line: UInt = #line) {
        let b = button(text)
        XCTAssertTrue(b.waitForExistence(timeout: 8), "ไม่พบปุ่ม \(text)", line: line)
        for _ in 0..<6 where !b.isHittable { app.swipeUp(velocity: .slow) }
        b.tap()
    }

    func tab(_ name: String) { app.buttons.matching(NSPredicate(format: "label == %@", name)).allElementsBoundByIndex.last!.tap() }

    func fill(_ field: String, _ text: String, line: UInt = #line) {
        let f = app.textFields[field].exists ? app.textFields[field] : app.secureTextFields[field]
        XCTAssertTrue(f.waitForExistence(timeout: 5), "ไม่พบช่อง \(field)", line: line)
        f.tap()
        f.typeText(text)
    }

    func see(_ text: String, line: UInt = #line) {
        let found = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
        XCTAssertTrue(found.waitForExistence(timeout: 8), "ไม่เห็นข้อความ \(text)", line: line)
    }

    /// เข้าสู่ระบบกับเซิร์ฟเวอร์จริง สร้างทริป ปิดเปิดแอป แล้วลบบัญชี (รันเมื่อมีบัญชีทดสอบเท่านั้น)
    func testLiveServer() throws {
        let env = ProcessInfo.processInfo.environment
        guard let email = env["LIVE_EMAIL"], let password = env["LIVE_PASSWORD"], !email.isEmpty else { throw XCTSkip("ไม่มีบัญชีทดสอบ") }
        tap("เข้าสู่ระบบ (Log In)")
        fill("อีเมล (Email)", email)
        fill("รหัสผ่าน (Password)", password)
        app.buttons.matching(NSPredicate(format: "label == %@", "เข้าสู่ระบบ")).firstMatch.tap()
        see("ยังไม่มีทริป")
        shot("empty")
        app.buttons["+ สร้างทริปใหม่"].tap()
        fill("ชื่อทริป", "Nan Trip")
        fill("จุดหมายปลายทาง", "Nan")
        tap("สร้างทริปเลย")
        see("OWNER")
        shot("created")
        app.terminate()
        app.launch()
        see("Nan Trip") // ยังล็อกอินอยู่ และข้อมูลมาจากเซิร์ฟเวอร์
        shot("relaunched")
        tab("โปรไฟล์")
        tap("แก้ไขโปรไฟล์")
        tap("ลบบัญชี")
        tap("ลบบัญชีของฉัน")
        see("GROUP TRIP")
    }

    /// สมัครสมาชิกใหม่ผ่านหน้าจอจริง แล้วลบบัญชีทิ้ง
    func testSignUp() throws {
        guard ProcessInfo.processInfo.environment["LIVE_SIGNUP"] == "true" else { throw XCTSkip("ไม่ได้สั่งทดสอบสมัคร") }
        tap("สมัครสมาชิกใหม่")
        fill("ชื่อที่แสดงในทริป (Display Name)*", "May")
        fill("อีเมล (Email)*", "ui-\(UUID().uuidString.prefix(8).lowercased())@example.com")
        // เปิดให้เห็นรหัส ระบบแนะนำรหัสผ่านของ iOS จะได้ไม่แย่งช่องไปจากตัวทดสอบ
        tap("แสดงรหัสผ่าน")
        tap("แสดงรหัสผ่าน")
        fill("รหัสผ่าน (Password อย่างน้อย 6 ตัวอักษร)*", "tripmate-77")
        fill("ยืนยันรหัสผ่าน (Confirm Password)*", "tripmate-77")
        shot("filled")
        tap("สมัครสมาชิกและเข้าใช้งาน")
        see("ยังไม่มีทริป")
        shot("signed-up")
        tab("โปรไฟล์")
        tap("แก้ไขโปรไฟล์")
        tap("ลบบัญชี")
        tap("ลบบัญชีของฉัน")
        see("GROUP TRIP")
    }

    func testAuthScreens() {
        see("GROUP TRIP")
        shot("landing")
        tap("สมัครสมาชิกใหม่")
        tap("สมัครสมาชิกและเข้าใช้งาน")
        see("รูปแบบอีเมลไม่ถูกต้อง")
        shot("register")
        tap("กลับ")
        tap("เข้าสู่ระบบ (Log In)")
        shot("login")
        tap("ลืมรหัสผ่าน")
        shot("forgot")
    }

    func testGuestTour() {
        tap("Guest Mode")
        see("Osaka & Kyoto 2026")
        shot("trip")
        tap("+ สร้างทริปใหม่")
        see("จุดหมายปลายทาง")
        shot("create-trip")
        tap("ปิด")
        tap("เข้าร่วมด้วยรหัสอื่น")
        fill("รหัสเชิญ", "CNX2026")
        tap("ค้นหาทริป")
        see("เชียงใหม่ 3 วัน 2 คืน")
        shot("join-trip")
        tap("ปิด")

        tab("แผนเที่ยว")
        see("Kansai International Airport")
        shot("plan")
        tap("Day 2")
        see("Fushimi Inari")
        tap("+ เพิ่ม")
        fill("ชื่อกิจกรรม", "Matcha")
        shot("add-activity")
        tap("เพิ่มกิจกรรม")
        see("Matcha")
        shot("plan-day2")

        tab("การเงิน")
        see("฿8,300.50")
        see("฿1,425.37")
        shot("money-top")
        app.swipeUp()
        shot("money-bottom")
        app.swipeDown(); app.swipeDown()
        tap("+ เพิ่มบิล")
        fill("ชื่อรายการ", "Taxi")
        fill("จำนวนเงิน (บาท)", "100")
        shot("add-bill")
        app.swipeUp()
        app.buttons["เพิ่มบิล"].tap()
        see("฿8,400.50")

        tab("ที่พัก")
        see("3/4 โหวต")
        shot("stay")
        tap("โหวตเลือกที่พักนี้")
        see("2/4 โหวต")

        tab("โปรไฟล์")
        see("โปรไฟล์ของฉัน")
        shot("profile")
        tap("แก้ไขโปรไฟล์")
        see("สีพื้นหลังรูปโปรไฟล์")
        shot("settings")
        tap("กลับ")
        tap("ช่องทางรับเงิน")
        see("การเงิน & ทริปของฉัน")
        shot("finance")
        tap("ดู QR Code")
        fill("เบอร์มือถือหรือเลขบัตรประชาชน", "0000000089")
        tap("บันทึก")
        see("QR พร้อมเพย์สำหรับรับเงิน")
        shot("qr")
    }
}
