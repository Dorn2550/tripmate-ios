# TripMate (เว็บแอป)

ใช้บัญชีและข้อมูลชุดเดียวกับแอป iPhone (Supabase) เปิดได้ทั้ง iPhone, Android และคอม

```bash
npm install
npm run dev     # ลองในเครื่อง
npm test        # ทดสอบการคิดเงินและ QR
npm run build   # ได้โฟลเดอร์ dist/ เอาขึ้นโฮสต์แบบ static ได้เลย
```

- ค่าเซิร์ฟเวอร์อยู่ใน `src/config.js` ถ้าเปลี่ยนโปรเจกต์ Supabase ต้องแก้ที่อยู่ใน `vercel.json` (connect-src) ด้วย
- ขึ้น Vercel: ตั้ง Root Directory เป็น `web`
- ติดตั้งบน iPhone: เปิดลิงก์ใน Safari > แชร์ > เพิ่มไปยังหน้าจอโฮม
- ลิงก์เชิญเพื่อนคือ `https://<เว็บ>/#/join/<รหัสเชิญ>`
