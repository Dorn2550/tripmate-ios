import { useState } from 'react'
import { ArrowRight, Check, QrCode, Receipt } from 'lucide-react'
import { useStore } from '../store.jsx'
import { baht, balances, parseBaht, settle, splitEven, total } from '../lib/money.js'
import { Empty, Field, Sheet, shortName, useForm } from '../ui.jsx'
import { NeedTrip } from './Trip.jsx'
import { QrSheet } from './Finance.jsx'

export default function Money() {
  const { me, trip, save, remove, say } = useStore()
  const [bill, setBill] = useState(null)
  const [qr, setQr] = useState(false)
  if (!trip) return <NeedTrip />

  const rows = balances(trip)
  const mine = rows.find((r) => r.id === trip.myId)
  const plan = settle(rows)
  const member = (id) => trip.members.find((m) => m.id === id)
  const name = (id) => shortName(member(id).name)

  return (
    <main className="page">
      <section className="hero">
        <div className="between">
          <div><small>ค่าใช้จ่ายรวมทั้งทริป (Integer Satang)</small><strong className="amount">{baht(total(trip))}</strong></div>
          <button className="btn primary" onClick={() => setBill({})}>+ เพิ่มบิล</button>
        </div>
        <dl className="line three">
          <div><dt>คุณจ่ายไป</dt><dd>{baht(mine.paid)}</dd></div>
          <div><dt>ส่วนแบ่งคุณ</dt><dd>{baht(mine.share)}</dd></div>
          <div><dt>ยอดสุทธิ</dt><dd className={mine.net > 0 ? 'lime' : mine.net < 0 ? 'rose' : ''}>{baht(mine.net, { sign: true })}</dd></div>
        </dl>
      </section>

      {!trip.bills.length ? (
        <Empty icon={Receipt} title="ยังไม่มีบิล" text="เพิ่มบิลแรก แล้วแอปจะคิดให้ว่าใครต้องโอนให้ใครเท่าไร" />
      ) : <>
        <section className="card stack">
          <div><h2>สรุปการโอนเงิน (Greedy Settlement)</h2><p className="muted">จับคู่ลูกหนี้สูงสุด ↔ เจ้าหนี้สูงสุด</p></div>
          {mine.net > 0 && me.prefs.autoQr && <button className="btn tint" onClick={() => setQr(true)}><QrCode size={16} /> แสดง QR รับเงินของฉัน</button>}
          {plan.map((t) => (
            <div className="box" key={t.from + t.to}>
              <div className="between">
                <span className="flow"><b className="from">{name(t.from)}</b><ArrowRight size={16} aria-label="โอนให้" /><b className="to">{name(t.to)}</b></span>
                <strong className="big-num">{baht(t.amount)}</strong>
              </div>
              <button className="btn outline-green" onClick={() => { save('transfers', t); say(`บันทึกแล้ว ${name(t.from)} โอนให้ ${name(t.to)}`) }}><Check size={16} strokeWidth={3} /> บันทึกว่าโอนแล้ว</button>
            </div>
          ))}
          {!plan.length && <p className="notice ok">เคลียร์ครบแล้ว ไม่มีใครค้างใคร</p>}
          {trip.transfers.length > 0 && (
            <div>
              <h3 className="mini">โอนแล้ว ({trip.transfers.length})</h3>
              <ul className="plain">
                {trip.transfers.map((t) => (
                  <li className="between" key={t.id}>
                    <span>{name(t.from)} → {name(t.to)} {baht(t.amount)}</span>
                    <button className="link" onClick={() => { remove('transfers', t.id); say('ยกเลิกรายการโอนแล้ว') }}>ยกเลิก</button>
                  </li>
                ))}
              </ul>
            </div>
          )}
        </section>

        <section className="card stack">
          <h2>ยอดสุทธิรายบุคคล (จ่ายจริง - ส่วนแบ่ง)</h2>
          {rows.map((r) => (
            <div className="box between" key={r.id}>
              <div><strong>{member(r.id).name}</strong><p className="muted">จ่าย {baht(r.paid)} • หาร {baht(r.share)}</p></div>
              <div className={'net ' + (r.net > 0 ? 'plus' : r.net < 0 ? 'minus' : '')}>
                <strong>{baht(r.net, { sign: true })}</strong><small>{r.net > 0 ? 'รอรับคืน' : r.net < 0 ? 'ต้องโอนออก' : 'เคลียร์แล้ว'}</small>
              </div>
            </div>
          ))}
        </section>

        <section className="card">
          <h2>รายการบิลทั้งหมด ({trip.bills.length})</h2>
          {trip.bills.map((b) => (
            <button className="bill" key={b.id} onClick={() => setBill(b)}>
              <span><strong>{b.title}</strong><small className="muted">{member(b.payer).name} สำรองจ่าย • หาร {b.split.length} คน</small></span>
              <strong className="big-num">{baht(b.amount)}</strong>
            </button>
          ))}
        </section>
      </>}
      {bill && <BillSheet bill={bill} onClose={() => setBill(null)} />}
      {qr && <QrSheet amount={mine.net} onClose={() => setQr(false)} />}
    </main>
  )
}

function BillSheet({ bill, onClose }) {
  const { trip, save, remove, say } = useStore()
  const f = useForm({
    title: bill.title || '',
    amount: bill.amount ? baht(bill.amount).slice(1) : '',
    payer: bill.payer || trip.myId,
    split: bill.split || trip.members.map((m) => m.id),
  })
  const v = f.values
  const amount = parseBaht(v.amount)
  const parts = amount && v.split.length ? Object.values(splitEven(amount, v.split)) : []
  const toggle = (id) => f.set('split', v.split.includes(id) ? v.split.filter((x) => x !== id) : [...v.split, id])
  const submit = (e) => {
    e.preventDefault()
    if (!f.check({
      title: !v.title.trim() && 'ใส่ชื่อรายการ',
      amount: !amount && 'ใส่จำนวนเงิน เช่น 350 หรือ 350.50',
      split: !v.split.length && 'เลือกคนหารอย่างน้อย 1 คน',
    })) return
    save('bills', { ...(bill.id && { id: bill.id }), title: v.title.trim(), amount, payer: v.payer, split: v.split })
    say(bill.id ? 'บันทึกบิลแล้ว' : 'เพิ่มบิลแล้ว')
    onClose()
  }
  return (
    <Sheet title={bill.id ? 'แก้ไขบิล' : 'เพิ่มบิล'} onClose={onClose}>
      <form className="stack" onSubmit={submit} noValidate>
        <Field hideLabel label="ชื่อรายการ" maxLength={120} placeholder="ชื่อรายการ เช่น มื้อเย็น" {...f.bind('title')} />
        <Field hideLabel label="จำนวนเงิน (บาท)" inputMode="decimal" {...f.bind('amount')} />
        <div className="field">
          <label htmlFor="payer">ใครสำรองจ่าย</label>
          <div className="control"><select id="payer" value={v.payer} onChange={(e) => f.set('payer', e.target.value)}>
            {trip.members.map((m) => <option key={m.id} value={m.id}>{m.name}</option>)}
          </select></div>
        </div>
        <fieldset>
          <legend>หารกับใครบ้าง</legend>
          <div className="checks">
            {trip.members.map((m) => (
              <label key={m.id}><input type="checkbox" checked={v.split.includes(m.id)} onChange={() => toggle(m.id)} /> {shortName(m.name)}</label>
            ))}
          </div>
          {f.errors.split && <p className="error" role="alert">{f.errors.split}</p>}
          {parts.length > 0 && <p className="hint">คนละ {baht(parts.at(-1))}{parts[0] !== parts.at(-1) && ` (${parts.filter((p) => p === parts[0]).length} คนแรกจ่าย ${baht(parts[0])})`}</p>}
        </fieldset>
        <button className="btn primary">{bill.id ? 'บันทึก' : 'เพิ่มบิล'}</button>
        {bill.id && <button type="button" className="btn danger-soft" onClick={() => { remove('bills', bill.id); say('ลบบิลแล้ว'); onClose() }}>ลบบิลนี้</button>}
      </form>
    </Sheet>
  )
}
