import { useEffect, useState } from 'react'
import QRCode from 'qrcode'
import { Copy, QrCode, Trash2 } from 'lucide-react'
import { useStore } from '../store.jsx'
import { uid } from '../lib/data.js'
import { baht, balances } from '../lib/money.js'
import { cleanPromptPay, maskPromptPay, promptPayPayload } from '../lib/promptpay.js'
import { monthYear } from '../lib/dates.js'
import { BackHeader, Field, Sheet, Toggle, copyText, go, shortName, useForm } from '../ui.jsx'

export default function Finance() {
  const { me, myTrips, selectTrip, setPref, updateMe, say } = useStore()
  const [sheet, setSheet] = useState(null)
  const masked = me.promptPay ? maskPromptPay(me.promptPay) : 'ยังไม่ได้ตั้งค่า'
  const copy = async () => {
    if (!me.promptPay) return setSheet('number')
    say((await copyText(me.promptPay)) ? 'คัดลอกเลขพร้อมเพย์แล้ว' : 'คัดลอกไม่ได้ในเบราว์เซอร์นี้')
  }
  return (
    <>
      <BackHeader title="การเงิน & ทริปของฉัน" to="/profile" extra={<span className="glass tiny">SATANG</span>} />
      <main className="page">
        <section className="hero">
          <div className="between"><span className="pp"><QrCode size={17} /> PromptPay</span><span className="pill solid">หลัก (Primary)</span></div>
          <strong className="amount">{masked}</strong>
          <p className="yellow">ชื่อบัญชี: {shortName(me.name)}</p>
          <div className="pair">
            <button className="btn glassy" onClick={() => setSheet('qr')}><QrCode size={16} /> ดู QR Code</button>
            <button className="btn glassy" onClick={copy}><Copy size={16} /> คัดลอกเลข</button>
          </div>
        </section>
        <section className="card list">
          <div className="list-head"><h2>บัญชีรับเงินอื่น</h2></div>
          {me.banks.map((b) => (
            <div className="row" key={b.id}>
              <span className="tile green"><b>{b.bank[0].toUpperCase()}</b></span>
              <span className="grow"><strong>{b.bank} •••• {b.last4}</strong><small className="muted">{b.holder}</small></span>
              <button className="icon-btn" aria-label={`ลบบัญชี ${b.bank}`} onClick={() => updateMe({ banks: me.banks.filter((x) => x.id !== b.id) })}><Trash2 size={18} /></button>
            </div>
          ))}
          <button className="row dashed" onClick={() => setSheet('account')}>+ เพิ่มบัญชีธนาคาร / PromptPay</button>
        </section>
        <section className="card list">
          <div className="list-head"><h2>การตั้งค่าหารเงิน</h2><span>PREFERENCES</span></div>
          <Toggle label="แสดง QR อัตโนมัติตอนสรุปยอดหนี้" checked={me.prefs.autoQr} onChange={(x) => setPref('autoQr', x)} />
          <div className="row"><span className="grow strong">ความแม่นยำการหารเงิน</span><span className="pill">Integer Satang (×100)</span></div>
        </section>
        <section className="card list">
          <div className="list-head"><h2>ประวัติทริปทั้งหมด</h2><span>{myTrips.length} ทริป</span></div>
          {myTrips.map((t) => {
            const rows = balances(t)
            const net = rows.find((r) => r.id === t.myId).net
            const cleared = t.bills.length > 0 && rows.every((r) => r.net === 0)
            return (
              <button className="row" key={t.id} onClick={() => { selectTrip(t.id); go('/money') }}>
                <span className="grow"><strong>{t.name}</strong><span className="tags"><span className="pill">{t.code}</span><small className="muted">{t.members.length} คน • {monthYear(t.start)}</small></span></span>
                <span className={'net ' + (net > 0 ? 'plus' : net < 0 ? 'minus' : '')}><strong>{baht(net, { sign: true })}</strong><span className={'pill ' + (cleared ? 'green' : 'orangepill')}>{cleared ? 'เคลียร์แล้ว' : 'กำลังดำเนินการ'}</span></span>
              </button>
            )
          })}
        </section>
      </main>
      {sheet === 'qr' && <QrSheet amount={0} onClose={() => setSheet(null)} />}
      {sheet === 'number' && <NumberSheet onDone={() => { setSheet(null); say('บันทึกพร้อมเพย์แล้ว') }} onClose={() => setSheet(null)} />}
      {sheet === 'account' && <AccountSheet onNumber={() => setSheet('number')} onClose={() => setSheet(null)} />}
    </>
  )
}

function NumberSheet({ onDone, onClose }) {
  const { me, updateMe } = useStore()
  const f = useForm({ number: me.promptPay || '' })
  const submit = (e) => {
    e.preventDefault()
    const n = cleanPromptPay(f.values.number)
    if (!f.check({ number: !n && 'ใส่เบอร์มือถือ 10 หลัก หรือเลขบัตรประชาชน 13 หลัก' })) return
    updateMe({ promptPay: n })
    onDone()
  }
  return (
    <Sheet title="ตั้งค่าพร้อมเพย์" onClose={onClose}>
      <form className="stack" onSubmit={submit} noValidate>
        <Field label="เบอร์มือถือหรือเลขบัตรประชาชน" inputMode="numeric" autoComplete="off" hint="เก็บในบัญชีของคุณ ใช้สร้าง QR รับเงิน" {...f.bind('number')} />
        <button className="btn primary">บันทึก</button>
      </form>
    </Sheet>
  )
}

function AccountSheet({ onNumber, onClose }) {
  const { me, updateMe, say } = useStore()
  const f = useForm({ bank: '', last4: '', holder: shortName(me.name) })
  const v = f.values
  const submit = (e) => {
    e.preventDefault()
    if (!f.check({ bank: !v.bank.trim() && 'ใส่ชื่อธนาคาร', last4: !/^\d{4}$/.test(v.last4) && 'ใส่ตัวเลข 4 ตัว', holder: !v.holder.trim() && 'ใส่ชื่อบัญชี' })) return
    updateMe({ banks: [...me.banks, { id: uid(), bank: v.bank.trim(), last4: v.last4, holder: v.holder.trim() }] })
    say('เพิ่มบัญชีแล้ว')
    onClose()
  }
  return (
    <Sheet title="เพิ่มบัญชีรับเงิน" onClose={onClose}>
      <form className="stack" onSubmit={submit} noValidate>
        <button type="button" className="btn tint" onClick={onNumber}><QrCode size={16} /> {me.promptPay ? 'เปลี่ยนเลขพร้อมเพย์' : 'ตั้งค่าพร้อมเพย์'}</button>
        <Field label="ธนาคาร" maxLength={40} {...f.bind('bank')} />
        <Field label="เลขบัญชี 4 ตัวท้าย" inputMode="numeric" maxLength={4} {...f.bind('last4')} />
        <Field label="ชื่อบัญชี" maxLength={60} {...f.bind('holder')} />
        <button className="btn primary">เพิ่มบัญชี</button>
      </form>
    </Sheet>
  )
}

export function QrSheet({ amount, onClose }) {
  const { me } = useStore()
  const [src, setSrc] = useState(null)
  useEffect(() => {
    if (me.promptPay) QRCode.toDataURL(promptPayPayload(me.promptPay, amount), { width: 440, margin: 2 }).then(setSrc)
  }, [me.promptPay, amount])
  if (!me.promptPay) return <NumberSheet onDone={() => {}} onClose={onClose} />
  return (
    <Sheet title="QR พร้อมเพย์" onClose={onClose}>
      <div className="qr">
        {src && <img src={src} width="220" height="220" alt="QR พร้อมเพย์สำหรับรับเงิน" />}
        <strong>{shortName(me.name)}</strong>
        <span className="muted">{maskPromptPay(me.promptPay)}</span>
        {amount > 0 ? <strong className="amount">{baht(amount)}</strong> : <span className="muted">ผู้โอนใส่จำนวนเงินเอง</span>}
      </div>
      <p className="hint center">ก่อนโอน ให้เพื่อนเช็กชื่อผู้รับในแอปธนาคารทุกครั้ง</p>
    </Sheet>
  )
}
