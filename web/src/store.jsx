import { createContext, useCallback, useContext, useEffect, useMemo, useRef, useState } from 'react'
import { SUPABASE_KEY, SUPABASE_URL } from './config.js'
import { apply, uid } from './lib/data.js'
import { createDemo } from './lib/demo.js'
import { createServer, SignedOut } from './lib/server.js'
import { baht } from './lib/money.js'
import { shortName } from './ui.jsx'

const Ctx = createContext(null)
export const useStore = () => useContext(Ctx)

const box = (area, key) => ({
  get: () => { try { return window[area].getItem(key) } catch { return null } },
  set: (v) => { try { v ? window[area].setItem(key, v) : window[area].removeItem(key) } catch { /* ไม่จำก็ได้ */ } },
})
const lastTrip = box('localStorage', 'tripmate:trip')
/** รหัสเชิญจากลิงก์หรือหน้าแรก รอเปิดหลังเข้าสู่ระบบ */
export const invite = box('sessionStorage', 'tripmate:invite')

const server = createServer({
  url: SUPABASE_URL,
  key: SUPABASE_KEY,
  storage: { getItem: (k) => localStorage.getItem(k), setItem: (k, v) => localStorage.setItem(k, v), removeItem: (k) => localStorage.removeItem(k) },
})

const COLORS = ['#FF7A00', '#14AE5C', '#40C0E7', '#D4537E', '#7F77DD', '#0D9488']

function news(old, fresh) {
  for (const t of fresh.trips) {
    const before = old.trips.find((x) => x.id === t.id)
    if (!before) continue
    const added = (list) => t[list].find((x) => !before[list].some((y) => y.id === x.id))
    const bill = fresh.me.prefs.notifyBill && added('bills')
    if (bill) return `บิลใหม่ใน ${t.name}: ${bill.title} ${baht(bill.amount)}`
    const paid = fresh.me.prefs.notifySummary && added('transfers')
    const name = (id) => shortName(t.members.find((m) => m.id === id)?.name || '-')
    if (paid) return `${name(paid.from)} โอนให้ ${name(paid.to)} ${baht(paid.amount)} แล้ว`
  }
}

export function StoreProvider({ children }) {
  // launching | failed | out | ready
  const [phase, setPhase] = useState(server.signedIn() ? 'launching' : 'out')
  const [data, setData] = useState(null)
  const [active, setActive] = useState(lastTrip.get)
  const [demo, setDemo] = useState(false)
  const [toast, setToast] = useState(null)
  const timer = useRef()
  // ส่วนที่งานเบื้องหลังต้องเห็นค่าล่าสุดเสมอ
  const live = useRef({ backend: null, data: null, queue: Promise.resolve(), pending: 0, revision: 0 }).current

  const say = useCallback((text) => {
    clearTimeout(timer.current)
    setToast(text)
    timer.current = setTimeout(() => setToast(null), 2800)
  }, [])

  const core = useMemo(() => {
    const show = (d) => { live.data = d; live.revision++; setData(d) }
    const select = (id) => { setActive(id); lastTrip.set(id) }
    const leave = () => {
      live.backend = null
      show(null)
      setDemo(false)
      select(null)
      setPhase('out')
    }
    const expire = () => { if (live.backend) { leave(); say(new SignedOut().message) } }

    async function open(backend) {
      live.backend = backend
      setDemo(backend !== server)
      if (!live.data) setPhase('launching')
      try {
        show(await backend.snapshot())
        setPhase('ready')
      } catch (e) {
        e instanceof SignedOut ? leave() : setPhase('failed')
      }
    }

    /** ดึงของใหม่ ข้ามไปถ้ายังมีงานที่ส่งไม่เสร็จ จะได้ไม่ทับของที่เพิ่งแก้ */
    async function refresh() {
      const { backend, revision } = live
      if (!backend || !live.data || live.pending) return
      try {
        const fresh = await backend.snapshot()
        if (revision !== live.revision || backend !== live.backend || JSON.stringify(fresh) === JSON.stringify(live.data)) return
        const text = news(live.data, fresh)
        show(fresh)
        if (text) say(text)
      } catch (e) {
        if (e instanceof SignedOut) expire()
      }
    }

    /** แสดงผลทันที แล้วส่งขึ้นเซิร์ฟเวอร์ตามลำดับ ถ้าส่งไม่ผ่านจะดึงของจริงกลับมา */
    function send(change) {
      const { backend } = live
      if (!backend || !live.data) return
      show(apply(live.data, change))
      live.pending++
      live.queue = live.queue.then(async () => {
        let error
        try { await backend.send(change) } catch (e) { error = e }
        live.pending--
        if (!error || backend !== live.backend) return
        if (error instanceof SignedOut) return expire()
        say(error.message)
        await refresh()
      })
    }

    async function switchTo(id) {
      select(id)
      await live.queue
      show(await live.backend.snapshot())
    }

    return {
      open, refresh, send, select, leave,
      async createTrip(info) { await switchTo(await live.backend.createTrip(info)) },
      preview: (code) => live.backend.preview(code),
      async join(code, claim) { await switchTo(await live.backend.join(code, claim)) },
      async logout() {
        const online = live.backend === server
        await live.queue
        leave()
        if (online) await server.signOut()
      },
      async deleteAccount() { await server.deleteAccount(); leave() },
      isPending: () => live.pending > 0,
    }
  }, [live, say])

  useEffect(() => {
    if (server.signedIn()) core.open(server)
    // ปิดหน้าทั้งที่ยังส่งไม่เสร็จ ให้เบราว์เซอร์เตือนก่อน
    const guard = (e) => core.isPending() && e.preventDefault()
    // ออกจากระบบในแท็บอื่น แท็บนี้ต้องออกด้วย
    const other = (e) => e.key === 'tripmate:session' && !e.newValue && live.backend === server && core.leave()
    addEventListener('beforeunload', guard)
    addEventListener('storage', other)
    return () => { removeEventListener('beforeunload', guard); removeEventListener('storage', other) }
  }, [core, live])

  // ซิงก์กับเพื่อนทุก 5 วินาทีเฉพาะตอนที่เปิดหน้าจออยู่
  useEffect(() => {
    if (phase !== 'ready' || demo) return
    let busy = false
    const tick = async () => {
      if (document.hidden || busy) return
      busy = true
      await core.refresh()
      busy = false
    }
    const id = setInterval(tick, 5000)
    document.addEventListener('visibilitychange', tick)
    return () => { clearInterval(id); document.removeEventListener('visibilitychange', tick) }
  }, [phase, demo, core])

  const me = data?.me || null
  const myTrips = data?.trips || []
  const trip = myTrips.find((t) => t.id === active) || myTrips[0] || null
  const updateMe = (patch) => core.send({ type: 'profile', profile: { ...me, ...patch } })

  const value = {
    phase, demo, me, trip, myTrips, toast, say, server,
    enter: () => core.open(server),
    enterDemo: () => core.open(createDemo()),
    logout: core.logout,
    deleteAccount: core.deleteAccount,
    selectTrip: core.select,
    createTrip: core.createTrip,
    preview: core.preview,
    join: core.join,
    updateMe,
    setPref: (key, v) => updateMe({ prefs: { ...me.prefs, [key]: v } }),
    editTrip: (info) => core.send({ type: 'editTrip', trip: trip.id, info }),
    deleteTrip: () => core.send({ type: 'deleteTrip', trip: trip.id }),
    addMember: (name) => core.send({
      type: 'addMember', trip: trip.id,
      member: { id: uid(), userID: null, name, email: '', color: COLORS[(trip.members.length - 1) % COLORS.length], role: 'MEMBER' },
    }),
    /** เพิ่มหรือแก้รายการใน activities / bills / transfers / hotels */
    save: (list, item) => core.send({ type: 'save', trip: trip.id, list, item: { ...item, id: item.id || uid() } }),
    remove: (list, id) => core.send({ type: 'remove', trip: trip.id, list, id }),
    toggleVote: (hotel) => core.send({
      type: 'vote', trip: trip.id, hotel, member: trip.myId, on: !trip.hotels.find((h) => h.id === hotel).votes.includes(trip.myId),
    }),
  }
  return <Ctx.Provider value={value}>{children}</Ctx.Provider>
}
