// รูปแบบข้อมูล: { me, trips } และการแก้ไขหนึ่งครั้ง (change) ใช้ทั้งอัปเดตหน้าจอทันทีและส่งขึ้นเซิร์ฟเวอร์

/** id แบบ UUID ใช้ร่วมกับฐานข้อมูลและแอป iPhone */
export function uid() {
  if (crypto.randomUUID) return crypto.randomUUID()
  const b = crypto.getRandomValues(new Uint8Array(16)) // http ธรรมดาไม่มี randomUUID
  b[6] = (b[6] & 15) | 64
  b[8] = (b[8] & 63) | 128
  return [...b].map((x, i) => ([4, 6, 8, 10].includes(i) ? '-' : '') + x.toString(16).padStart(2, '0')).join('')
}

export const DEFAULT_PREFS = { notifyBill: true, notifySummary: true, hideDebt: false, autoQr: true }

/** สมาชิกในทริปมี id ของตัวเอง ไม่ใช่ id บัญชี จึงจำไว้ว่าฉันคือสมาชิกคนไหน */
export function normalize({ me, trips }) {
  return {
    me: { ...me, prefs: { ...DEFAULT_PREFS, ...me.prefs } },
    trips: trips.map((t) => ({ ...t, myId: t.members.find((m) => m.userID === me.id)?.id })),
  }
}

export function apply(data, c) {
  const edit = (fn) => ({ ...data, trips: data.trips.map((t) => (t.id === c.trip ? { ...t, ...fn(t) } : t)) })
  switch (c.type) {
    case 'profile':
      return {
        me: c.profile,
        trips: data.trips.map((t) => ({ ...t, members: t.members.map((m) => (m.id === t.myId ? { ...m, name: c.profile.name } : m)) })),
      }
    case 'editTrip': return edit(() => c.info)
    case 'deleteTrip': return { ...data, trips: data.trips.filter((t) => t.id !== c.trip) }
    case 'addMember': return edit((t) => ({ members: [...t.members, c.member] }))
    case 'save':
      return edit((t) => ({
        [c.list]: t[c.list].some((x) => x.id === c.item.id)
          ? t[c.list].map((x) => (x.id === c.item.id ? { ...x, ...c.item } : x))
          : [...t[c.list], c.item],
      }))
    case 'remove': return edit((t) => ({ [c.list]: t[c.list].filter((x) => x.id !== c.id) }))
    case 'vote':
      return edit((t) => ({
        hotels: t.hotels.map((h) => (h.id !== c.hotel ? h : { ...h, votes: [...h.votes.filter((v) => v !== c.member), ...(c.on ? [c.member] : [])] })),
      }))
  }
}
