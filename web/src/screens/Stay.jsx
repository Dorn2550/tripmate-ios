import { useState } from 'react'
import { Building2, Check, Trophy } from 'lucide-react'
import { useStore } from '../store.jsx'
import { baht, parseBaht } from '../lib/money.js'
import { Empty, Field, Sheet, shortName, useForm } from '../ui.jsx'
import { NeedTrip } from './Trip.jsx'

export default function Stay() {
  const { trip, toggleVote } = useStore()
  const [editing, setEditing] = useState(null)
  if (!trip) return <NeedTrip />
  const people = trip.members.length
  const best = Math.max(0, ...trip.hotels.map((h) => h.votes.length))
  const names = (h) => trip.members.filter((m) => h.votes.includes(m.id)).map((m) => shortName(m.name)).join(', ')
  return (
    <main className="page">
      <div className="between">
        <div><h2>โหวตเลือกที่พัก ({trip.hotels.length})</h2><p className="muted">เลือกโรงแรมที่ถูกใจที่สุดสำหรับทริปนี้</p></div>
        <button className="btn primary small" onClick={() => setEditing({})}>+ เพิ่ม</button>
      </div>
      {trip.hotels.map((h) => {
        const top = best > 0 && h.votes.length === best
        const voted = h.votes.includes(trip.myId)
        const pct = Math.round((h.votes.length / people) * 100)
        return (
          <article className={'card hotel' + (top ? ' top' : '')} key={h.id}>
            <div className="between start">
              <div>
                {top && <span className="pill solid"><Trophy size={13} /> Top Pick</span>}
                <h3><button className="plain-btn" onClick={() => setEditing(h)} aria-label={'แก้ไข ' + h.name}>{h.name}</button></h3>
                <p className="price"><strong>{baht(h.price)}</strong> / คืน</p>
              </div>
              <span className="pill count">{h.votes.length}/{people} โหวต</span>
            </div>
            <div className="bar" role="img" aria-label={`ได้ ${pct}%`}><i style={{ width: pct + '%' }} /></div>
            <div className="between muted"><span>ผู้โหวต: {names(h) || 'ยังไม่มี'}</span><span>{pct}%</span></div>
            <button className={'btn ' + (voted ? 'green' : 'soft')} aria-pressed={voted} onClick={() => toggleVote(h.id)}>
              {voted ? <><Check size={16} strokeWidth={3} /> โหวตแล้ว (แตะเพื่อยกเลิก)</> : '👍 โหวตเลือกที่พักนี้'}
            </button>
          </article>
        )
      })}
      {!trip.hotels.length && <Empty icon={Building2} title="ยังไม่มีที่พักให้โหวต" text="กด + เพิ่ม เพื่อใส่โรงแรมที่สนใจ แล้วให้ทุกคนช่วยเลือก" />}
      {editing && <HotelSheet hotel={editing} onClose={() => setEditing(null)} />}
    </main>
  )
}

function HotelSheet({ hotel, onClose }) {
  const { save, remove, say } = useStore()
  const f = useForm({ name: hotel.name || '', price: hotel.price ? baht(hotel.price).slice(1) : '' })
  const submit = (e) => {
    e.preventDefault()
    const price = parseBaht(f.values.price)
    if (!f.check({ name: !f.values.name.trim() && 'ใส่ชื่อที่พัก', price: !price && 'ใส่ราคา เช่น 3650' })) return
    save('hotels', { ...(hotel.id ? { id: hotel.id } : { votes: [] }), name: f.values.name.trim(), price })
    say(hotel.id ? 'บันทึกแล้ว' : 'เพิ่มที่พักแล้ว')
    onClose()
  }
  return (
    <Sheet title={hotel.id ? 'แก้ไขที่พัก' : 'เพิ่มที่พัก'} onClose={onClose}>
      <form className="stack" onSubmit={submit} noValidate>
        <Field hideLabel label="ชื่อที่พัก" maxLength={120} {...f.bind('name')} />
        <Field hideLabel label="ราคาต่อคืน (บาท)" inputMode="decimal" {...f.bind('price')} />
        <button className="btn primary">{hotel.id ? 'บันทึก' : 'เพิ่มที่พัก'}</button>
        {hotel.id && <button type="button" className="btn danger-soft" onClick={() => { remove('hotels', hotel.id); say('ลบที่พักแล้ว'); onClose() }}>ลบที่พักนี้</button>}
      </form>
    </Sheet>
  )
}
