import { useState } from 'react'
import { ChevronRight, Copy, LogOut, Shield } from 'lucide-react'
import { useStore } from '../store.jsx'
import { balances } from '../lib/money.js'
import { Avatar, BackHeader, Confirm, Field, Sheet, Submit, Toggle, monogram, useForm } from '../ui.jsx'

const COLORS = [['#FF7A00', 'ส้ม'], ['#1B2A4C', 'กรมท่า'], ['#0D9488', 'เขียวทีล'], ['#4F46E5', 'ม่วง']]

const num = (satang) => `${satang < 0 ? '-' : ''}${Math.floor(Math.abs(satang) / 100)}.${String(Math.abs(satang) % 100).padStart(2, '0')}`
// ใส่ ' นำหน้าข้อความที่ขึ้นต้นด้วยเครื่องหมายสูตร ไม่ให้ Excel รันเป็นสูตร
const cell = (v) => `"${String(v).replace(/^([=+\-@\t\r])/, "'$1").replace(/"/g, '""')}"`

export function tripsToCsv(trips) {
  const lines = [['ทริป', 'ประเภท', 'รายการ', 'จำนวนเงิน (บาท)', 'ผู้จ่าย', 'ผู้หาร / ผู้รับ'].map(cell).join(',')]
  for (const t of trips) {
    const name = (id) => t.members.find((m) => m.id === id).name
    for (const b of t.bills) lines.push([cell(t.name), cell('บิล'), cell(b.title), num(b.amount), cell(name(b.payer)), cell(b.split.map(name).join(', '))].join(','))
    for (const x of t.transfers) lines.push([cell(t.name), cell('โอนคืน'), cell(''), num(x.amount), cell(name(x.from)), cell(name(x.to))].join(','))
    for (const r of balances(t)) lines.push([cell(t.name), cell('ยอดสุทธิ'), cell(''), num(r.net), cell(name(r.id)), cell('')].join(','))
  }
  return '\uFEFF' + lines.join('\r\n')
}

export default function Settings() {
  const { me, demo, myTrips, updateMe, setPref, logout, deleteAccount, say } = useStore()
  const [changing, setChanging] = useState(false)
  const [deleting, setDeleting] = useState(false)
  const f = useForm({ name: me.name, bio: me.bio, color: me.color })
  const v = f.values
  const submit = (e) => {
    e.preventDefault()
    if (!f.check({ name: !v.name.trim() && 'ใส่ชื่อที่แสดง' })) return
    updateMe({ name: v.name.trim(), bio: v.bio.trim(), color: v.color })
    say('บันทึกการเปลี่ยนแปลงแล้ว')
  }
  const exportCsv = () => {
    const url = URL.createObjectURL(new Blob([tripsToCsv(myTrips)], { type: 'text/csv;charset=utf-8' }))
    Object.assign(document.createElement('a'), { href: url, download: 'tripmate-expenses.csv' }).click()
    setTimeout(() => URL.revokeObjectURL(url), 1000)
    say('ส่งออกไฟล์ CSV แล้ว')
  }
  return (
    <>
      <BackHeader title="ตั้งค่า & โปรไฟล์" to="/profile" />
      <main className="page">
        <form className="card stack" onSubmit={submit} noValidate>
          <div className="colorpick">
            <Avatar name={v.name} text={monogram(v.name)} color={v.color} size={56} />
            <fieldset><legend>สีพื้นหลังรูปโปรไฟล์</legend>
              <div className="swatches">{COLORS.map(([c, n]) => <input type="radio" name="color" key={c} aria-label={n} checked={v.color === c} onChange={() => f.set('color', c)} style={{ '--c': c }} />)}</div>
            </fieldset>
          </div>
          <Field label="ชื่อที่แสดง" maxLength={60} {...f.bind('name')} />
          <Field label="คำอธิบายสั้นๆ" maxLength={200} {...f.bind('bio')} />
          <div className="verified"><Field label="อีเมล" value={me.email} readOnly /></div>
          <button className="btn primary">บันทึกการเปลี่ยนแปลง</button>
        </form>
        <section className="card list">
          <div className="list-head"><h2>การแจ้งเตือน & แอป</h2><span>PREFS</span></div>
          <Toggle label="แจ้งเตือนเมื่อเพื่อนเพิ่มค่าใช้จ่าย" checked={me.prefs.notifyBill} onChange={(x) => setPref('notifyBill', x)} />
          <Toggle label="แจ้งเตือนสรุปยอด & โอนเงิน" checked={me.prefs.notifySummary} onChange={(x) => setPref('notifySummary', x)} />
          <Toggle label="ซ่อนยอดหนี้ในหน้าแชร์สาธารณะ" checked={me.prefs.hideDebt} onChange={(x) => setPref('hideDebt', x)} />
          <div className="row"><span className="grow strong">สกุลเงินหลัก</span><span className="pill">THB ฿</span></div>
          <div className="row"><span className="grow strong">ภาษา</span><span className="pill">ไทย</span></div>
        </section>
        <section className="card list">
          <div className="list-head"><h2>ความปลอดภัย</h2><span>SECURITY</span></div>
          {!demo && <button className="row" onClick={() => setChanging(true)}><span className="tile blue"><Shield size={18} /></span><span className="grow strong">เปลี่ยนรหัสผ่าน</span><ChevronRight size={18} /></button>}
          <button className="row" onClick={exportCsv}><span className="tile green"><Copy size={18} /></span><span className="grow strong">ส่งออกประวัติค่าใช้จ่าย (CSV)</span><ChevronRight size={18} /></button>
        </section>
        <button className="btn danger-soft" onClick={logout}><LogOut size={16} /> ออกจากระบบ (Log Out)</button>
        {!demo && <button className="link rose-link" onClick={() => setDeleting(true)}>ลบบัญชี</button>}
        <p className="center muted">TripMate v1.2.0 • Integer Satang Engine</p>
      </main>
      {deleting && <Confirm title="ลบบัญชีถาวร?" action="ลบบัญชีของฉัน" onClose={() => setDeleting(false)} onConfirm={deleteAccount}
        text="โปรไฟล์และทริปที่มีคุณคนเดียวจะถูกลบ กู้คืนไม่ได้ ทริปที่มีเพื่อนอยู่จะยังเหลือชื่อคุณในบิลเพื่อให้ยอดของเพื่อนไม่เพี้ยน" />}
      {changing && <PasswordSheet onClose={() => setChanging(false)} />}
    </>
  )
}

function PasswordSheet({ onClose }) {
  const { me, server, say } = useStore()
  const f = useForm({ old: '', password: '', confirm: '' })
  const v = f.values
  const submit = (e) => {
    e.preventDefault()
    if (!f.check({
      old: !v.old && 'ใส่รหัสผ่านเดิม',
      password: v.password.length < 6 && 'ต้องมีอย่างน้อย 6 ตัวอักษร',
      confirm: v.confirm !== v.password && 'รหัสผ่านไม่ตรงกัน',
    })) return
    f.run(async () => {
      await server.signIn(me.email, v.old).catch((e) => { throw new Error(e.message === 'อีเมลหรือรหัสผ่านไม่ถูกต้อง' ? 'รหัสผ่านเดิมไม่ถูกต้อง' : e.message) })
      await server.setPassword(v.password)
      say('เปลี่ยนรหัสผ่านแล้ว')
      onClose()
    })
  }
  return (
    <Sheet title="เปลี่ยนรหัสผ่าน" onClose={onClose}>
      <form className="stack" onSubmit={submit} noValidate>
        <Field label="รหัสผ่านเดิม" type="password" autoComplete="current-password" {...f.bind('old')} />
        <Field label="รหัสผ่านใหม่" type="password" autoComplete="new-password" {...f.bind('password')} />
        <Field label="ยืนยันรหัสผ่านใหม่" type="password" autoComplete="new-password" {...f.bind('confirm')} />
        <Submit form={f}>บันทึกรหัสผ่านใหม่</Submit>
      </form>
    </Sheet>
  )
}
