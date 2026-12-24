import { useState } from 'react'
import { CalendarDays, Clock, MapPin, SquarePen, Trash2 } from 'lucide-react'
import { useStore } from '../store.jsx'
import { dayCount } from '../lib/dates.js'
import { Confirm, Empty, Field, Sheet, useForm } from '../ui.jsx'
import { NeedTrip } from './Trip.jsx'

export default function Plan() {
  const { trip } = useStore()
  return trip ? <Days key={trip.id} trip={trip} /> : <NeedTrip />
}

function Days({ trip }) {
  const { remove, say } = useStore()
  const [day, setDay] = useState(0)
  const [editing, setEditing] = useState(null)
  const [deleting, setDeleting] = useState(null)
  // ถ้าย่อวันทริป กิจกรรมของวันที่เกินมายังต้องเปิดดูได้
  const days = Math.max(dayCount(trip.start, trip.end), ...trip.activities.map((a) => a.day))
  const list = trip.activities
    .filter((a) => !day || a.day === day)
    .sort((a, b) => a.day - b.day || a.time.localeCompare(b.time))
  return (
    <main className="page plan">
      <div className="daybar">
        <div className="chips">
          <button aria-pressed={day === 0} onClick={() => setDay(0)}>ทั้งหมด ({trip.activities.length})</button>
          {[...Array(days)].map((_, i) => (
            <button key={i} aria-pressed={day === i + 1} onClick={() => setDay(i + 1)}>Day {i + 1}</button>
          ))}
        </div>
        <button className="btn primary small" onClick={() => setEditing({ day: day || 1 })}>+ เพิ่ม</button>
      </div>
      {list.map((a) => (
        <article className="card activity" key={a.id}>
          <div className="between">
            <div className="tags"><span className="tag navy">Day {a.day}</span><span className="tag time"><Clock size={14} /> {a.time}</span></div>
            <div>
              <button className="icon-btn" onClick={() => setEditing(a)} aria-label={'แก้ไข ' + a.title}><SquarePen size={19} /></button>
              <button className="icon-btn" onClick={() => setDeleting(a)} aria-label={'ลบ ' + a.title}><Trash2 size={19} /></button>
            </div>
          </div>
          <h2>{a.title}</h2>
          {a.place && <p className="place"><MapPin size={14} /> {a.place}</p>}
          {a.note && <p className="memo">📝 {a.note}</p>}
        </article>
      ))}
      {!list.length && <Empty icon={CalendarDays} title={day ? `Day ${day} ยังว่างอยู่` : 'ยังไม่มีแผนเที่ยว'} text="กด + เพิ่ม เพื่อใส่กิจกรรมแรก" />}
      {editing && <ActivitySheet item={editing} days={days} onClose={() => setEditing(null)} />}
      {deleting && (
        <Confirm title="ลบกิจกรรมนี้?" text={deleting.title} action="ลบกิจกรรม" onClose={() => setDeleting(null)}
          onConfirm={() => { remove('activities', deleting.id); setDeleting(null); say('ลบกิจกรรมแล้ว') }} />
      )}
    </main>
  )
}

function ActivitySheet({ item, days, onClose }) {
  const { save, say } = useStore()
  const f = useForm({ day: item.day, time: item.time || '10:00', title: item.title || '', place: item.place || '', note: item.note || '' })
  const v = f.values
  const submit = (e) => {
    e.preventDefault()
    if (!f.check({ time: !v.time && 'เลือกเวลา', title: !v.title.trim() && 'ใส่ชื่อกิจกรรม' })) return
    save('activities', { ...(item.id && { id: item.id }), day: Number(v.day), time: v.time, title: v.title.trim(), place: v.place.trim(), note: v.note.trim() })
    say(item.id ? 'บันทึกแล้ว' : 'เพิ่มกิจกรรมแล้ว')
    onClose()
  }
  return (
    <Sheet title={item.id ? 'แก้ไขกิจกรรม' : 'เพิ่มกิจกรรมในแผนเที่ยว'} onClose={onClose}>
      <form className="stack" onSubmit={submit} noValidate>
        <div className="pair top">
          <div className="field">
            <label className="sr" htmlFor="act-day">วัน</label>
            <div className="control"><select id="act-day" value={v.day} onChange={(e) => f.set('day', e.target.value)}>
              {[...Array(days)].map((_, i) => <option key={i} value={i + 1}>Day {i + 1}</option>)}
            </select></div>
          </div>
          <Field hideLabel label="เวลา" type="time" {...f.bind('time')} />
        </div>
        <Field hideLabel label="ชื่อกิจกรรม" maxLength={120} {...f.bind('title')} />
        <Field hideLabel label="สถานที่" maxLength={200} {...f.bind('place')} />
        <Field hideLabel label="หมายเหตุเพิ่มเติม" maxLength={500} {...f.bind('note')} />
        <button className="btn primary">{item.id ? 'บันทึก' : 'เพิ่มกิจกรรม'}</button>
      </form>
    </Sheet>
  )
}
