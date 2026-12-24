// คุยกับ Supabase ผ่าน REST ตรง ๆ คำสั่งเดียวกับแอป iPhone
import { normalize } from './data.js'

export class AppError extends Error {}
export class SignedOut extends AppError {
  constructor() { super('เซสชันหมดอายุ เข้าสู่ระบบอีกครั้ง') }
}
class Trouble extends AppError {} // เน็ตหลุดหรือเซิร์ฟเวอร์ล่ม ไม่ใช่ความผิดของ token
class Unauthorized extends Error {}

const TROUBLE = 'เซิร์ฟเวอร์มีปัญหา ลองใหม่อีกครั้ง'
const TOO_OFTEN = 'ลองบ่อยเกินไป รอสักครู่แล้วลองใหม่'
const BY_CODE = {
  invalid_credentials: 'อีเมลหรือรหัสผ่านไม่ถูกต้อง',
  user_already_exists: 'อีเมลนี้มีบัญชีอยู่แล้ว',
  email_exists: 'อีเมลนี้มีบัญชีอยู่แล้ว',
  email_not_confirmed: 'ยังไม่ได้ยืนยันอีเมล',
  weak_password: 'รหัสผ่านง่ายเกินไป ลองตั้งให้ยาวขึ้น',
  same_password: 'รหัสผ่านใหม่ต้องไม่ซ้ำกับรหัสเดิม',
  otp_expired: 'รหัสไม่ถูกต้องหรือหมดอายุ',
  otp_disabled: 'รหัสไม่ถูกต้องหรือหมดอายุ',
  email_address_invalid: 'อีเมลนี้ใช้ไม่ได้',
  validation_failed: 'อีเมลนี้ใช้ไม่ได้',
  email_address_not_authorized: 'เซิร์ฟเวอร์ยังส่งอีเมลหาคุณไม่ได้ (ผู้ดูแลต้องตั้งค่า SMTP)',
  over_email_send_rate_limit: TOO_OFTEN,
  over_request_rate_limit: TOO_OFTEN,
  signup_disabled: 'ปิดรับสมัครอยู่',
}
const BY_MESSAGE = {
  TRIP_NOT_FOUND: 'ไม่พบทริปจากรหัสนี้ ลองเช็กตัวสะกดอีกครั้ง',
  ALREADY_CLAIMED: 'มีคนใช้ชื่อนี้ไปแล้ว เลือกใหม่อีกครั้ง',
}

const cut = (s, n) => [...String(s ?? '')].slice(0, n).join('')

export function createServer({ url, key, storage }) {
  const KEY = 'tripmate:session'
  let memory = null // เผื่อเบราว์เซอร์ไม่ให้ใช้ localStorage
  const load = () => {
    try { return JSON.parse(storage.getItem(KEY)) || null } catch { return memory }
  }
  const store = (s) => {
    memory = s
    try { s ? storage.setItem(KEY, JSON.stringify(s)) : storage.removeItem(KEY) } catch { /* อยู่ได้จนปิดแท็บ */ }
  }

  async function request(method, path, { body, token, prefer } = {}) {
    let res
    try {
      res = await fetch(`${url}/${path}`, {
        method,
        cache: 'no-store',
        signal: AbortSignal.timeout(20000),
        headers: {
          apikey: key,
          'Content-Type': 'application/json',
          ...(token && { Authorization: 'Bearer ' + token }),
          ...(prefer && { Prefer: prefer }),
        },
        body: body && JSON.stringify(body),
      })
    } catch {
      throw new Trouble('ต่ออินเทอร์เน็ตไม่ได้ ลองใหม่อีกครั้ง')
    }
    const text = await res.text().catch(() => '')
    let data = null
    try { data = text ? JSON.parse(text) : null } catch { /* ไม่ใช่ JSON */ }
    if (res.ok) return data
    if (res.status === 401 && token) throw new Unauthorized()
    if (res.status >= 500) throw new Trouble(TROUBLE)
    throw new AppError(
      BY_CODE[data?.error_code] || BY_CODE[data?.code] || BY_MESSAGE[data?.message] ||
      (res.status === 429 ? TOO_OFTEN : 'ทำรายการไม่สำเร็จ ข้อมูลอาจเพิ่งถูกแก้หรือลบไป'))
  }

  const auth = (path, body) => request('POST', 'auth/v1/' + path, { body })
  function adopt(r) {
    if (!r?.access_token || !r.refresh_token) return false
    store({ access: r.access_token, refresh: r.refresh_token, expires: Date.now() + (r.expires_in || 3600) * 1000 })
    return true
  }

  // refresh token ใช้ได้ครั้งเดียว ถ้าเปิดหลายแท็บต้องต่ออายุทีละแท็บ แล้วแท็บอื่นอ่านค่าที่ได้ใหม่
  let refreshing = null
  const lock = (fn) => (globalThis.navigator?.locks ? navigator.locks.request('tripmate-refresh', fn) : fn())
  function freshToken(rejected) {
    const s = load()
    if (!s) return Promise.reject(new SignedOut())
    if (s.access !== rejected && s.expires - Date.now() > 60000) return Promise.resolve(s.access)
    return (refreshing ||= lock(async () => {
      const now = load()
      if (!now) throw new SignedOut()
      if (now.access !== s.access) return now.access
      try {
        if (!adopt(await auth('token?grant_type=refresh_token', { refresh_token: now.refresh }))) throw new SignedOut()
      } catch (e) {
        if (e instanceof Trouble) throw e
        store(null)
        throw new SignedOut()
      }
      return load().access
    }).finally(() => { refreshing = null }))
  }

  async function authorized(method, path, options) {
    const token = await freshToken()
    try {
      return await request(method, path, { ...options, token })
    } catch (e) {
      if (!(e instanceof Unauthorized)) throw e
    }
    try {
      return await request(method, path, { ...options, token: await freshToken(token) })
    } catch (e) {
      if (!(e instanceof Unauthorized)) throw e
      store(null)
      throw new SignedOut()
    }
  }

  const rpc = (name, body = {}) => authorized('POST', 'rest/v1/rpc/' + name, { body })
  const QUIET = 'return=minimal'
  const patch = (table, id, body) => authorized('PATCH', `rest/v1/${table}?id=eq.${id}`, { body, prefer: QUIET })
  const del = (table, id) => authorized('DELETE', `rest/v1/${table}?id=eq.${id}`, { prefer: QUIET })
  const row = {
    activities: (a) => ({ day: a.day, time: a.time, title: cut(a.title, 120), place: cut(a.place, 200), note: cut(a.note, 500) }),
    bills: (b) => ({ title: cut(b.title, 120), amount: b.amount, payer: b.payer, split: b.split }),
    transfers: (t) => ({ from_member: t.from, to_member: t.to, amount: t.amount }),
    hotels: (h) => ({ name: cut(h.name, 120), price: h.price }),
  }
  const info = (i) => ({ name: cut(i.name, 80), dest: cut(i.dest, 120) })

  return {
    signedIn: () => !!load(),
    /** true = เข้าใช้ได้เลย, false = ต้องยืนยันอีเมลด้วยรหัสก่อน */
    async signUp({ name, email, password }) {
      const r = await auth('signup', { email, password, data: { name: cut(name, 60) } })
      if (adopt(r)) return true
      // Supabase ไม่บอกตรง ๆ ว่าอีเมลซ้ำ แต่ส่ง identities ว่างมา
      if (r?.identities?.length === 0) throw new AppError('อีเมลนี้มีบัญชีอยู่แล้ว')
      return false
    },
    async signIn(email, password) {
      if (!adopt(await auth('token?grant_type=password', { email, password }))) throw new AppError(TROUBLE)
    },
    requestReset: (email) => auth('recover', { email }),
    resendSignUp: (email) => auth('resend', { type: 'signup', email }),
    async verify(email, token, type) {
      if (!adopt(await auth('verify', { type, email, token }))) throw new AppError(BY_CODE.otp_expired)
    },
    setPassword: (password) => authorized('PUT', 'auth/v1/user', { body: { password } }),
    async signOut() {
      const s = load()
      store(null)
      if (s) await request('POST', 'auth/v1/logout?scope=local', { token: s.access }).catch(() => {})
    },
    async deleteAccount() {
      await rpc('delete_account')
      store(null)
    },

    snapshot: async () => normalize(await rpc('app_snapshot')),
    createTrip: (i) => rpc('create_trip', { ...Object.fromEntries(Object.entries(info(i)).map(([k, v]) => ['p_' + k, v])), p_start: i.start, p_end: i.end }),
    preview: (code) => rpc('preview_trip', { p_code: code }),
    join: (code, claim) => rpc('join_trip', { p_code: code, p_claim: claim || null }),

    send(c) {
      switch (c.type) {
        case 'profile': {
          const p = c.profile
          return patch('profiles', p.id, { name: cut(p.name, 60), bio: cut(p.bio, 200), color: p.color, prompt_pay: p.promptPay || null, banks: p.banks, prefs: p.prefs })
        }
        case 'editTrip': return patch('trips', c.trip, { ...info(c.info), start_date: c.info.start, end_date: c.info.end })
        case 'deleteTrip': return del('trips', c.trip)
        case 'addMember':
          return authorized('POST', 'rest/v1/members', { prefer: QUIET, body: { id: c.member.id, trip_id: c.trip, name: cut(c.member.name, 60), color: c.member.color } })
        case 'save':
          return authorized('POST', `rest/v1/${c.list}?on_conflict=id`, {
            prefer: 'resolution=merge-duplicates,' + QUIET, body: { ...row[c.list](c.item), id: c.item.id, trip_id: c.trip },
          })
        case 'remove': return del(c.list, c.id)
        case 'vote':
          return c.on
            ? authorized('POST', 'rest/v1/votes', { prefer: 'resolution=ignore-duplicates,' + QUIET, body: { hotel_id: c.hotel, member_id: c.member } })
            : authorized('DELETE', `rest/v1/votes?hotel_id=eq.${c.hotel}&member_id=eq.${c.member}`, { prefer: QUIET })
      }
    },
  }
}
