// ข้อมูลตัวอย่างตามที่ออกแบบไว้ใน Figma

const P = {
  dorn: { id: 'dorn', name: 'ดรณ์ (Dorn)', email: 'dorn@tripmate.app', color: '#3A7BD5' },
  ninja: { id: 'ninja', name: 'นินจา (Ninja)', email: 'ninja@tripmate.app', color: '#FF7A00' },
  pj: { id: 'pj', name: 'พีเจ (PJ)', email: 'pj@tripmate.app', color: '#14AE5C' },
  fah: { id: 'fah', name: 'ฟ้า (Fah)', email: 'fah@tripmate.app', color: '#40C0E7' },
  mint: { id: 'mint', name: 'มิ้นท์ (Mint)', email: 'mint@tripmate.app', color: '#D4537E' },
}
const team = (owner, ...ids) => [owner, ...ids].map((id) => ({ ...P[id], userID: id, role: id === owner ? 'OWNER' : 'MEMBER' }))

export function seed() {
  return {
    me: {
      id: 'dorn', name: 'ดรณ์ (Dorn)', email: 'dorn@tripmate.app', bio: 'สายลุยญี่ปุ่น & แพลนทริปเป๊ะทุกสตางค์', color: '#FF7A00',
      promptPay: null, banks: [{ id: 'kbank', bank: 'KBank', last4: '4821', holder: 'ดรณ์ ร.' }], prefs: {},
    },
    trips: [
      {
        id: 'osaka',
        name: 'Osaka & Kyoto 2026',
        dest: 'โอซาก้า - เกียวโต, ญี่ปุ่น',
        start: '2026-11-10',
        end: '2026-11-15',
        code: 'OSAKA26',
        members: team('dorn', 'ninja', 'pj', 'fah'),
        activities: [
          { id: 'a1', day: 1, time: '09:30', title: 'ถึงสนามบินคันไซ (KIX) & รับบัตรรถไฟ', place: 'Kansai International Airport', note: 'รับบัตร Haruka Express + ICOCA ที่เคาน์เตอร์ JR' },
          { id: 'a2', day: 1, time: '18:00', title: 'เดินเล่นย่านโดทงโบริ & ทานปิ้งย่าง', place: 'Dotonbori, Namba', note: 'ถ่ายรูปป้ายกูลิโกะและแวะร้านทาโกะยากิ' },
          { id: 'a3', day: 2, time: '08:00', title: 'ศาลเจ้าฟูชิมิอินาริ (เสาโทริอิพันต้น)', place: 'Fushimi Inari Taisha, Kyoto', note: 'ออกเดินทางเช้าก่อนทัวร์ลง' },
          { id: 'a4', day: 3, time: '10:30', title: 'ปราสาทโอซาก้า & ตลาดคุโรมง', place: 'Osaka Castle Park', note: 'แวะทานซาชิมิสดๆ มื้อเที่ยง' },
        ],
        bills: [
          { id: 'b1', title: 'ตั๋วรถไฟ Haruka Express (4 ที่นั่ง)', amount: 480000, payer: 'dorn', split: ['dorn', 'ninja', 'pj', 'fah'] },
          { id: 'b2', title: 'มื้อเย็นเนื้อย่าง Yakiniku Dotonbori', amount: 350050, payer: 'ninja', split: ['dorn', 'ninja', 'pj', 'fah'] },
        ],
        transfers: [],
        hotels: [
          { id: 'h1', name: 'Cross Hotel Osaka (ใกล้ป้ายกูลิโกะ)', price: 420000, votes: ['dorn', 'ninja', 'fah'] },
          { id: 'h2', name: 'Hotel Gracery Osaka Namba', price: 365000, votes: ['pj'] },
        ],
      },
      {
        id: 'khaoyai',
        name: 'Khao Yai Weekend',
        dest: 'เขาใหญ่, นครราชสีมา',
        start: '2026-09-12',
        end: '2026-09-13',
        code: 'KYAI26',
        members: team('ninja', 'dorn', 'pj', 'fah', 'mint'),
        activities: [],
        bills: [{ id: 'b1', title: 'บ้านพักพูลวิลล่า', amount: 750000, payer: 'ninja', split: ['ninja', 'dorn', 'pj', 'fah', 'mint'] }],
        transfers: ['dorn', 'pj', 'fah', 'mint'].map((id) => ({ id: 't-' + id, from: id, to: 'ninja', amount: 150000 })),
        hotels: [],
      },
      {
        id: 'hatyai',
        name: 'Hat Yai Food Trip',
        dest: 'หาดใหญ่, สงขลา',
        start: '2026-06-05',
        end: '2026-06-07',
        code: 'HYAI26',
        members: team('dorn', 'pj', 'mint'),
        activities: [],
        bills: [{ id: 'b1', title: 'ติ่มซำ & ชาบู', amount: 186000, payer: 'dorn', split: ['dorn', 'pj', 'mint'] }],
        transfers: ['pj', 'mint'].map((id) => ({ id: 't-' + id, from: id, to: 'dorn', amount: 62000 })),
        hotels: [],
      },
    ],
    // ยังไม่ได้เข้าร่วม ใช้ลองปุ่ม "เข้าร่วมด้วยรหัสอื่น"
    catalog: [
      {
        id: 'chiangmai',
        name: 'เชียงใหม่ 3 วัน 2 คืน',
        dest: 'เชียงใหม่',
        start: '2027-01-15',
        end: '2027-01-17',
        code: 'CNX2026',
        members: team('mint', 'ninja'),
        activities: [{ id: 'a1', day: 1, time: '16:00', title: 'ไหว้พระธาตุดอยสุเทพ', place: 'วัดพระธาตุดอยสุเทพ', note: '' }],
        bills: [],
        transfers: [],
        hotels: [],
      },
    ],
  }
}
