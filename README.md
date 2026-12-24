# TripMate สำหรับ iPhone

แอป SwiftUI (iOS 17 ขึ้นไป) ทำตามดีไซน์ใน Figma ใช้ Supabase เป็นฐานข้อมูลออนไลน์ เพื่อนหลายคนแก้ทริปเดียวกันได้จากคนละเครื่อง ไม่ใช้ไลบรารีภายนอก

ลองได้ทันทีด้วย **Guest Mode** (ข้อมูลตัวอย่าง ไม่ถูกบันทึก)

## 1. Build แอป

**ไม่มี Mac:** ทุกครั้งที่ push โค้ด GitHub จะ build และกดใช้แอปทุกหน้าใน iPhone จำลองให้ ดูผลที่แท็บ **Actions** ภาพหน้าจอล่าสุดอยู่ในสาขา `screenshots`

**มี Mac:** เปิด `TripMate.xcodeproj` ด้วย Xcode 16 ขึ้นไป เลือก iPhone Simulator แล้วกด Run

ลงในเครื่องจริง: ใน Xcode > TripMate > Signing & Capabilities เลือก Team ของคุณ และเปลี่ยน Bundle Identifier จาก `com.dorn2550.tripmate` เป็นชื่อของคุณ จะขึ้น TestFlight หรือ App Store ต้องสมัคร Apple Developer Program

ไม่มี Mac: ใน GitHub ไปที่ Actions > IPA > Run workflow จะได้ `TripMate.ipa` ในสาขา `ipa` แล้วลงจาก Windows ด้วย Sideloadly หรือใช้ `xtool install TripMate.ipa` ใน WSL กับ Apple ID ฟรีอยู่ได้ครั้งละ 7 วัน

## 2. Supabase

โปรเจกต์ `tripmate` (สิงคโปร์) ติดตั้งฐานข้อมูลและใส่ค่าใน `TripMate/Config.swift` แล้ว key ในไฟล์นั้นเป็นแบบ publishable เปิดเผยได้ **ห้ามใส่ secret key หรือ service_role**

เปิด **Confirm email** และตั้ง **Custom SMTP** ไว้แล้ว สมัครใหม่หรือลืมรหัสผ่านจะได้รับรหัสทางอีเมล

ถ้าจะย้ายไปโปรเจกต์อื่น: รัน `supabase/schema.sql` ใน SQL Editor แล้วเปลี่ยนค่าใน `Config.swift`

โปรเจกต์ใหม่ต้องตั้งค่าอีเมลเองด้วย

1. ตั้ง **Custom SMTP** ใน Authentication เพราะตัวส่งอีเมลที่แถมมาส่งได้เฉพาะคนในทีมของโปรเจกต์
2. วางเนื้อหาจาก `supabase/email-templates` ใน Email Templates แบบ **Confirm sign up** และ **Reset password** (ต้องมี `{{ .Token }}`)
3. เปิด **Confirm email**

## โครงสร้าง

| ที่ | หน้าที่ |
|---|---|
| `TripMate/Screens/AuthScreens.swift` | Figma หน้า 1–7 |
| `TripMate/Screens/TripScreen.swift` | หน้า 8, 13, 14, 22 |
| `TripMate/Screens/PlanScreen.swift` | หน้า 9, 15–21 |
| `TripMate/Screens/MoneyScreen.swift` | หน้า 10 |
| `TripMate/Screens/StayScreen.swift` | หน้า 11 |
| `TripMate/Screens/ProfileScreens.swift` | หน้า 12, 23, 24 |
| `TripMate/Theme.swift` | สีและสไตล์ปุ่ม |
| `Core/` | คิดเงิน QR พร้อมเพย์ คุยกับเซิร์ฟเวอร์ และการซิงก์ พร้อมชุดทดสอบ |
| `supabase/schema.sql` | ตาราง และกฎว่าใครเห็นหรือแก้อะไรได้ |

## การทำงานที่ควรรู้

- แอปดึงข้อมูลใหม่ทุก 5 วินาทีขณะเปิดอยู่ ดึงหน้าจอลงเพื่ออัปเดตทันทีได้
- แก้อะไรแล้วหน้าจอเปลี่ยนทันที ถ้าส่งขึ้นเซิร์ฟเวอร์ไม่สำเร็จจะแจ้งและกลับเป็นข้อมูลเดิม ยังไม่รองรับการแก้ตอนออฟไลน์
- ใครก็ตามที่มีรหัสเชิญเข้าทริปได้ และสมาชิกทุกคนแก้บิลได้ ลบทริปได้เฉพาะเจ้าของ
- แจ้งเตือนเรื่องบิลและการโอนขึ้นในแอปตอนเปิดอยู่เท่านั้น ยังไม่มี push notification

## ทดสอบ

```bash
swift test --package-path Core
```

ทดสอบกับเซิร์ฟเวอร์จริงด้วย: ตั้ง `TRIPMATE_TEST_URL` และ `TRIPMATE_TEST_KEY` เป็นโปรเจกต์ทดลองที่ปิด Confirm email ก่อนรัน
