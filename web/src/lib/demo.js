// Guest Mode: ทริปตัวอย่างในหน่วยความจำ ปิดหรือรีเฟรชแล้วเริ่มใหม่
import { AppError } from './server.js'
import { apply, normalize, uid } from './data.js'
import { seed } from '../seed.js'

export function createDemo() {
  let { me, trips, catalog } = seed()
  let data = normalize({ me, trips })
  const find = (code) => {
    const t = [...data.trips, ...catalog].find((x) => x.code === code.trim().toUpperCase())
    if (!t) throw new AppError('ไม่พบทริปจากรหัสนี้ (โหมดตัวอย่างลอง CNX2026)')
    return t
  }
  const seat = (role, color) => ({ id: uid(), userID: me.id, name: data.me.name, email: me.email, color, role })
  const add = (t) => { data = normalize({ me: data.me, trips: [t, ...data.trips] }); return t.id }
  return {
    snapshot: async () => data,
    send: async (c) => { data = apply(data, c) },
    createTrip: async (info) => add({
      id: uid(), ...info, code: 'TRIP' + String(1000 + Math.floor(Math.random() * 9000)), members: [seat('OWNER', '#3A7BD5')],
      activities: [], bills: [], transfers: [], hotels: [],
    }),
    preview: async (code) => {
      const t = find(code)
      return { name: t.name, dest: t.dest, members: t.members.length, joined: !!t.myId, unclaimed: t.members.filter((m) => !m.userID).map(({ id, name }) => ({ id, name })) }
    },
    join: async (code, claim) => {
      const t = find(code)
      if (t.myId) return t.id
      catalog = catalog.filter((x) => x.id !== t.id)
      const mine = seat('MEMBER', '#D4537E')
      return add({
        ...t,
        members: claim ? t.members.map((m) => (m.id === claim ? { ...m, userID: me.id, name: data.me.name, email: me.email } : m)) : [...t.members, mine],
      })
    },
  }
}
