// เงินทุกจำนวนเก็บเป็น "สตางค์" (จำนวนเต็ม) เพื่อไม่ให้ทศนิยมคลาดเคลื่อน

/** 830050 -> "฿8,300.50" */
export function baht(satang, { sign = false } = {}) {
  const abs = Math.abs(satang)
  const whole = String(Math.floor(abs / 100)).replace(/\B(?=(\d{3})+$)/g, ',')
  const frac = String(abs % 100).padStart(2, '0')
  const prefix = satang < 0 ? '-' : sign && satang > 0 ? '+' : ''
  return `${prefix}฿${whole}.${frac}`
}

/** "3,500.5" -> 350050, คืน null ถ้าไม่ใช่จำนวนเงินที่ใช้ได้ */
export function parseBaht(text) {
  const m = /^(\d{1,9})(?:\.(\d{1,2}))?$/.exec(String(text).replace(/[,\s฿]/g, ''))
  if (!m) return null
  const value = Number(m[1]) * 100 + Number((m[2] || '').padEnd(2, '0'))
  return value > 0 ? value : null
}

/** หารเท่ากัน เศษสตางค์แจกทีละ 1 ตามลำดับ ผลรวมจึงเท่ายอดบิลเสมอ */
export function splitEven(amount, ids) {
  const base = Math.floor(amount / ids.length)
  const extra = amount % ids.length
  return Object.fromEntries(ids.map((id, i) => [id, base + (i < extra ? 1 : 0)]))
}

/** ยอดของแต่ละคน: จ่ายจริง, ส่วนแบ่ง และยอดสุทธิ (บวก = รอรับคืน) */
export function balances(trip) {
  const rows = new Map(trip.members.map((m) => [m.id, { id: m.id, paid: 0, share: 0, net: 0 }]))
  for (const bill of trip.bills) {
    rows.get(bill.payer).paid += bill.amount
    // เรียงตามลำดับสมาชิกเสมอ ผลหารจะได้ไม่เปลี่ยนตามลำดับที่กดเลือก
    const ids = trip.members.map((m) => m.id).filter((id) => bill.split.includes(id))
    for (const [id, part] of Object.entries(splitEven(bill.amount, ids))) rows.get(id).share += part
  }
  for (const r of rows.values()) r.net = r.paid - r.share
  for (const t of trip.transfers) {
    rows.get(t.from).net += t.amount
    rows.get(t.to).net -= t.amount
  }
  return [...rows.values()]
}

/** Greedy: จับคู่ลูกหนี้สูงสุดกับเจ้าหนี้สูงสุดไปเรื่อย ๆ โอนไม่เกิน (จำนวนคน - 1) ครั้ง */
export function settle(rows) {
  const net = rows.map((r) => ({ id: r.id, v: r.net }))
  const result = []
  for (;;) {
    const debtor = net.reduce((a, b) => (b.v < a.v ? b : a))
    const creditor = net.reduce((a, b) => (b.v > a.v ? b : a))
    if (debtor.v >= 0 || creditor.v <= 0) return result
    const amount = Math.min(-debtor.v, creditor.v)
    debtor.v += amount
    creditor.v -= amount
    result.push({ from: debtor.id, to: creditor.id, amount })
  }
}

export const total = (trip) => trip.bills.reduce((s, b) => s + b.amount, 0)
