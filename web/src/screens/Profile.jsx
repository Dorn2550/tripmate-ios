import { useState } from 'react'
import { Check, ChevronRight, Copy, LogOut, Pencil, Plane, QrCode, Shield, User, Wallet } from 'lucide-react'
import { useStore } from '../store.jsx'
import { baht, balances } from '../lib/money.js'
import { maskPromptPay } from '../lib/promptpay.js'
import { Avatar, go, monogram } from '../ui.jsx'
import { QrSheet } from './Finance.jsx'
import { shareTrip } from './Trip.jsx'

export default function Profile() {
  const store = useStore()
  const { me, trip, myTrips, logout } = store
  const [qr, setQr] = useState(false)
  const mine = (t) => balances(t).find((r) => r.id === t.myId)
  const net = myTrips.reduce((s, t) => s + mine(t).net, 0)
  const friends = new Set(myTrips.flatMap((t) => t.members.map((m) => m.userID || m.id)).filter((id) => id !== me.id)).size
  const now = trip && mine(trip)
  const masked = me.promptPay ? maskPromptPay(me.promptPay) : 'ยังไม่ตั้งค่า'
  const menu = [
    ['แก้ไขข้อมูลส่วนตัว', null, 'blue', User, '/settings'],
    ['ช่องทางรับเงิน & PromptPay', masked, 'orange', Wallet, '/finance'],
    ['ทริปของฉันทั้งหมด', `${myTrips.length} ทริป`, 'green', Plane, '/finance'],
    ['ความปลอดภัย & การแจ้งเตือน', null, 'blue', Shield, '/settings'],
  ]
  return (
    <>
      <header className="head profile-head">
        <div className="between"><h1>โปรไฟล์ของฉัน</h1><button className="glass square" onClick={() => go('/settings')} aria-label="แก้ไขโปรไฟล์"><Pencil size={17} /></button></div>
        <div className="me">
          <span className="ring"><Avatar name={me.name} text={monogram(me.name)} color={me.color} size={58} /><i><Check size={11} strokeWidth={4} /></i></span>
          <div><strong>{me.name} <span className="glass tiny">Member</span></strong><p>{me.email}</p></div>
        </div>
        <p>{me.bio || 'ยังไม่ได้ใส่คำอธิบาย'}</p>
      </header>
      <main className="page pull">
        <dl className="card stats">
          <div><dd>{myTrips.length}</dd><dt>ทริปทั้งหมด</dt></div>
          <div><dd>{friends}</dd><dt>เพื่อนร่วมทริป</dt></div>
          <div><dd className={net > 0 ? 'plus' : net < 0 ? 'minus' : ''}>{baht(net, { sign: true })}</dd><dt>ยอดสุทธิรวม</dt></div>
        </dl>
        {trip && (
          <section className="card stack">
            <div><h2>{trip.name}</h2><div className="tags"><span className="pill">{trip.code}</span><span className="pill green">{now.net.toLocaleString('en-US')} satang</span></div></div>
            <div className="pair">
              <div className="box"><small className="muted">จ่ายสำรองแล้ว</small><strong>{baht(now.paid)}</strong></div>
              <div className="box"><small className="muted">ส่วนแบ่งของฉัน</small><strong>{baht(now.share)}</strong></div>
            </div>
            <div className="pair qr-pair">
              <button className="btn primary" onClick={() => setQr(true)}><QrCode size={16} /> แสดง QR PromptPay</button>
              <button className="btn outline" onClick={() => shareTrip(store)}><Copy size={16} /> คัดลอกลิงก์</button>
            </div>
          </section>
        )}
        <section className="card list">
          {menu.map(([label, tag, tone, Icon, to]) => (
            <button className="row" key={label} onClick={() => go(to)}>
              <span className={'tile ' + tone}><Icon size={18} /></span><span className="grow strong">{label}</span>{tag && <span className="pill">{tag}</span>}<ChevronRight size={18} />
            </button>
          ))}
          <button className="row red" onClick={logout}><span className="tile redtile"><LogOut size={18} /></span><span className="grow strong">ออกจากระบบ (Log Out)</span></button>
        </section>
      </main>
      {qr && <QrSheet amount={Math.max(0, now.net)} onClose={() => setQr(false)} />}
    </>
  )
}
