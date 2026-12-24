import { useEffect, useState } from 'react'
import { ArrowRight, Compass, MapPin, Pencil, Plus, Share2 } from 'lucide-react'
import { useStore } from '../store.jsx'
import { balances, baht, total } from '../lib/money.js'
import { dayCount, isoFromToday } from '../lib/dates.js'
import { Avatar, Confirm, Empty, Field, Sheet, Submit, copyText, useForm } from '../ui.jsx'

export async function shareTrip({ trip, me, demo, say }) {
  const net = balances(trip).find((r) => r.id === trip.myId).net
  const text = [
    `ชวนไปทริป ${trip.name} (${trip.dest})`,
    `${trip.start} → ${trip.end}`,
    ...(demo ? [] : [`เข้าร่วมที่ ${location.origin}${location.pathname}#/join/${trip.code}`]),
    `${demo ? '' : 'หรือ'}ใส่รหัสเชิญ ${trip.code} ใน TripMate`,
    // ตั้งค่า "ซ่อนยอดหนี้ในหน้าแชร์สาธารณะ"
    ...(me.prefs.hideDebt || !trip.bills.length ? [] : [`ค่าใช้จ่ายรวม ${baht(total(trip))} ยอดสุทธิของฉัน ${baht(net, { sign: true })}`]),
  ].join('\n')
  if (navigator.share) {
    try { return await navigator.share({ title: trip.name, text }) } catch (e) { if (e.name === 'AbortError') return }
  }
  say((await copyText(text)) ? 'คัดลอกข้อความเชิญแล้ว วางส่งให้เพื่อนได้เลย' : `คัดลอกไม่ได้ รหัสเชิญคือ ${trip.code}`)
}

export default function Trip() {
  const store = useStore()
  const { trip } = store
  const [sheet, setSheet] = useState(null)
  const close = () => setSheet(null)
  const sheets = (
    <>
      {sheet === 'create' && <TripSheet onClose={close} />}
      {sheet === 'edit' && <TripSheet trip={trip} onClose={close} />}
      {sheet === 'join' && <JoinSheet onClose={close} />}
      {sheet === 'member' && <MemberSheet onClose={close} />}
    </>
  )
  if (!trip)
    return (
      <main className="page">
        <Empty icon={Compass} title="ยังไม่มีทริป" text="สร้างทริปแรก หรือใส่รหัสเชิญที่เพื่อนส่งมา">
          <button className="btn blue" onClick={() => setSheet('create')}><Plus size={16} strokeWidth={3} /> สร้างทริปใหม่</button>
          <button className="btn soft" onClick={() => setSheet('join')}>เข้าร่วมด้วยรหัสเชิญ</button>
        </Empty>
        {sheets}
      </main>
    )
  return (
    <main className="page">
      <section className="hero">
        <div className="between">
          <span className="pill solid">ACTIVE TRIP</span>
          <button className="icon-btn light" onClick={() => setSheet('edit')} aria-label="แก้ไขทริป"><Pencil size={17} /></button>
        </div>
        <h2>{trip.name}</h2>
        <p><MapPin size={14} /> {trip.dest}</p>
        <div className="between line"><span className="dates">{trip.start} <ArrowRight size={13} /> {trip.end}</span><strong className="yellow">รวม {baht(total(trip))}</strong></div>
      </section>

      <section className="card stack">
        <div className="between">
          <div><p className="muted">รหัสเชิญชวนเพื่อน (INVITE CODE)</p><strong className="code">{trip.code}</strong></div>
          <button className="btn share" onClick={() => shareTrip(store)}><Share2 size={18} /> แชร์ลิงก์</button>
        </div>
        <hr />
        <div className="pair">
          <button className="btn blue" onClick={() => setSheet('create')}>+ สร้างทริปใหม่</button>
          <button className="btn soft" onClick={() => setSheet('join')}>เข้าร่วมด้วยรหัสอื่น</button>
        </div>
      </section>

      <section className="card">
        <div className="between">
          <h2>สมาชิกในทริป ({trip.members.length} คน)</h2>
          <button className="link accent" onClick={() => setSheet('member')}>+ เพิ่มเพื่อน</button>
        </div>
        <ul className="members">
          {trip.members.map((m) => (
            <li key={m.id}>
              <Avatar name={m.name} color={m.color} />
              <div className="grow"><strong>{m.name} {m.id === trip.myId && <small className="you">(คุณ)</small>}</strong><p className="muted">{m.email || 'เพิ่มโดยเพื่อนในทริป'}</p></div>
              <span className={'pill ' + (m.role === 'OWNER' ? 'bluepill' : '')}>{m.role}</span>
            </li>
          ))}
        </ul>
      </section>
      {sheets}
    </main>
  )
}

export function TripSheet({ trip, onClose }) {
  const { createTrip, editTrip, deleteTrip, say } = useStore()
  const [asking, setAsking] = useState(false)
  const f = useForm(trip ? { name: trip.name, dest: trip.dest, start: trip.start, end: trip.end } : { name: '', dest: '', start: isoFromToday(14), end: isoFromToday(17) })
  const v = f.values
  const submit = (e) => {
    e.preventDefault()
    if (!f.check({
      name: !v.name.trim() && 'ใส่ชื่อทริป',
      dest: !v.dest.trim() && 'ใส่จุดหมายปลายทาง',
      start: !v.start && 'เลือกวันไป',
      end: !v.end ? 'เลือกวันกลับ' : v.end < v.start ? 'วันกลับต้องไม่ก่อนวันไป' : dayCount(v.start, v.end) > 60 && 'ทริปยาวได้ไม่เกิน 60 วัน',
    })) return
    const info = { name: v.name.trim(), dest: v.dest.trim(), start: v.start, end: v.end }
    f.run(async () => {
      trip ? editTrip(info) : await createTrip(info)
      say(trip ? 'บันทึกทริปแล้ว' : 'สร้างทริปแล้ว')
      onClose()
    })
  }
  if (asking)
    return <Confirm title="ลบทริปนี้?" text={`แผนเที่ยว บิล และผลโหวตของ ${trip.name} จะหายไปทั้งหมด กู้คืนไม่ได้`} action="ลบทริป"
      onClose={() => setAsking(false)} onConfirm={() => { deleteTrip(); say('ลบทริปแล้ว'); onClose() }} />
  return (
    <Sheet title={trip ? 'แก้ไขทริป' : 'สร้างทริปใหม่'} onClose={onClose}>
      <form className="stack" onSubmit={submit} noValidate>
        <Field hideLabel label="ชื่อทริป" maxLength={80} placeholder="ชื่อทริป เช่น ทริปภูเก็ต 4 วัน 3 คืน" {...f.bind('name')} />
        <Field hideLabel label="จุดหมายปลายทาง" maxLength={120} placeholder="จุดหมายปลายทาง เช่น ภูเก็ต" {...f.bind('dest')} />
        <div className="pair top">
          <Field label="วันไป" type="date" {...f.bind('start')} />
          <Field label="วันกลับ" type="date" {...f.bind('end')} />
        </div>
        <Submit form={f}>{trip ? 'บันทึก' : 'สร้างทริปเลย'}</Submit>
        {trip && trip.members.find((m) => m.id === trip.myId)?.role === 'OWNER' && <button type="button" className="btn danger-soft" onClick={() => setAsking(true)}>ลบทริป</button>}
      </form>
    </Sheet>
  )
}

export function JoinSheet({ code = '', onClose }) {
  const { preview, join, say } = useStore()
  const f = useForm({ code })
  const [found, setFound] = useState(null)
  const [claim, setClaim] = useState('')
  const find = () => f.run(async () => setFound(await preview(f.values.code.trim())), 'code')
  useEffect(() => { if (code) find() }, []) // eslint-disable-line
  const submit = (e) => {
    e.preventDefault()
    if (!found) return f.check({ code: !f.values.code.trim() && 'ใส่รหัสเชิญก่อน' }) && find()
    f.run(async () => {
      await join(f.values.code.trim(), claim)
      say(found.joined ? `เปิด ${found.name} แล้ว` : 'เข้าร่วมทริปแล้ว')
      onClose()
    })
  }
  const seat = (id, name) => (
    <label key={id}><input type="radio" name="seat" checked={claim === id} onChange={() => setClaim(id)} /> {name}</label>
  )
  return (
    <Sheet title="เข้าร่วมทริปด้วยรหัสเชิญ" onClose={onClose}>
      <form className="stack" onSubmit={submit} noValidate>
        <Field hideLabel label="รหัสเชิญ" placeholder="กรอกรหัสเชิญ" autoCapitalize="characters" autoComplete="off" {...f.bind('code')}
          onChange={(e) => { f.set('code', e.target.value); setFound(null); setClaim('') }} />
        {found && (
          <div className="box" role="status"><strong>{found.name}</strong><p className="muted">{found.dest} • สมาชิก {found.members} คน{found.joined && ' • คุณอยู่ในทริปนี้แล้ว'}</p></div>
        )}
        {found && !found.joined && found.unclaimed.length > 0 && (
          <fieldset>
            <legend>เพื่อนใส่ชื่อคุณไว้แล้วหรือยัง?</legend>
            <div className="checks one">{found.unclaimed.map((s) => seat(s.id, s.name))}{seat('', 'ไม่มีชื่อฉัน เข้าเป็นคนใหม่')}</div>
          </fieldset>
        )}
        <Submit form={f} className="blue">{!found ? 'ค้นหาทริป' : found.joined ? 'เปิดทริปนี้' : 'เข้าร่วมทริป'}</Submit>
      </form>
    </Sheet>
  )
}

function MemberSheet({ onClose }) {
  const { trip, addMember, say } = useStore()
  const f = useForm({ name: '' })
  const submit = (e) => {
    e.preventDefault()
    const name = f.values.name.trim()
    if (!f.check({ name: !name ? 'ใส่ชื่อเพื่อน' : trip.members.some((m) => m.name === name) && 'มีชื่อนี้ในทริปแล้ว' })) return
    addMember(name)
    say(`เพิ่ม ${name} แล้ว`)
    onClose()
  }
  return (
    <Sheet title="เพิ่มเพื่อนเข้าทริป" onClose={onClose}>
      <form className="stack" onSubmit={submit} noValidate>
        <Field label="ชื่อเพื่อน" maxLength={60} hint="เพิ่มชื่อไว้หารเงินได้เลย ถ้าเพื่อนสมัครทีหลังแล้วใส่รหัสเชิญ จะเลือกชื่อนี้เป็นของตัวเองได้" {...f.bind('name')} />
        <button className="btn primary">เพิ่มเพื่อน</button>
      </form>
    </Sheet>
  )
}

export const NeedTrip = () => (
  <main className="page"><Empty icon={Compass} title="ยังไม่มีทริป" text="กดปุ่ม + ด้านบนเพื่อสร้างทริปแรก หรือไปที่แท็บทริปเพื่อใส่รหัสเชิญ" /></main>
)
