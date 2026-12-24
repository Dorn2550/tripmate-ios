# TripMate สำหรับ iPhone

แอป SwiftUI (iOS 17 ขึ้นไป) ทำตามดีไซน์ใน Figma ใช้ Supabase เป็นฐานข้อมูลออนไลน์ เพื่อนหลายคนแก้ทริปเดียวกันได้จากคนละเครื่อง ไม่ใช้ไลบรารีภายนอก

ถ้ายังไม่ตั้งค่า Supabase แอปเปิดได้ด้วย **Guest Mode** (ข้อมูลตัวอย่าง ไม่ถูกบันทึก)

## 1. Build แอป

**ไม่มี Mac:** สร้าง repository ใน GitHub แล้วอัปทุกไฟล์ในโฟลเดอร์นี้ขึ้นไป (รวมโฟลเดอร์ `.github`) GitHub จะทดสอบ build บน Mac ในคลาวด์ และเปิดแอปถ่ายภาพหน้าจอให้ ดูผลที่แท็บ **Actions** > รอบล่าสุด > ไฟล์ `tripmate-ios`

**มี Mac:** เปิด `TripMate.xcodeproj` ด้วย Xcode 16 ขึ้นไป เลือก iPhone Simulator แล้วกด Run

ลงในเครื่องจริง: ใน Xcode > TripMate > Signing & Capabilities เลือก Team ของคุณ และเปลี่ยน Bundle Identifier จาก `com.example.tripmate` เป็นชื่อของคุณ (ถ้าเปลี่ยน ให้แก้ชื่อเดียวกันใน `.github/workflows/ios.yml` ด้วย) จะขึ้น TestFlight หรือ App Store ต้องสมัคร Apple Developer Program

## 2. ตั้งค่า Supabase

1. สร้างโปรเจกต์ใหม่ที่ supabase.com
2. เปิด **SQL Editor** วางเนื้อหาไฟล์ `supabase/schema.sql` ทั้งหมด แล้วกด Run
3. คัดลอก Project URL และ publishable key มาใส่ใน `TripMate/Config.swift` **ห้ามใส่ secret key หรือ service_role**
4. ช่วงทดลอง: ปิด **Confirm email** ใน Authentication > Sign In / Providers > Email จะสมัครแล้วเข้าได้เลย

### ก่อนเปิดให้คนอื่นใช้

ลืมรหัสผ่านและยืนยันอีเมลใช้รหัสที่ส่งทางอีเมล ต้องทำสองอย่างนี้ก่อนจึงจะใช้ได้

1. ตั้ง **Custom SMTP** ใน Authentication เพราะตัวส่งอีเมลที่แถมมาส่งได้เฉพาะคนในทีมของโปรเจกต์
2. แก้ Email Templates แบบ **Confirm sign up** และ **Reset password** ให้มี `{{ .Token }}` เช่น `รหัสของคุณคือ {{ .Token }}`

จากนั้นเปิด Confirm email กลับ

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
