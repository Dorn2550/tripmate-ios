import { useEffect, useRef, useState } from 'react'
import { Check, ChevronDown, LogOut, Plane, Plus } from 'lucide-react'
import { useStore } from '../store.jsx'
import { Avatar } from '../ui.jsx'
import { TripSheet } from './Trip.jsx'

export default function TripHeader() {
  const { me, demo, trip, myTrips, selectTrip, logout } = useStore()
  const [open, setOpen] = useState(false)
  const [creating, setCreating] = useState(false)
  const box = useRef(null)

  useEffect(() => {
    if (!open) return
    const away = (e) => (e.type === 'keydown' ? e.key === 'Escape' : !box.current.contains(e.target)) && setOpen(false)
    addEventListener('mousedown', away)
    addEventListener('keydown', away)
    return () => { removeEventListener('mousedown', away); removeEventListener('keydown', away) }
  }, [open])

  return (
    <header className="head trip-head">
      <div className="between">
        <div className="who">
          <Avatar name={me.name} color="rgba(255,255,255,.18)" size={30} />
          <div><strong>{me.name}</strong><small>{demo ? 'โหมดตัวอย่าง ข้อมูลไม่ถูกบันทึก' : me.email}</small></div>
        </div>
        <button className="glass" onClick={logout}><LogOut size={16} /> ออกจากระบบ</button>
      </div>
      <div className="picker" ref={box}>
        <button className={'select' + (open ? ' open' : '')} aria-expanded={open} onClick={() => setOpen(!open)} disabled={!trip}>
          <Plane size={16} /><span>{trip?.name || 'ยังไม่มีทริป'}</span><ChevronDown size={20} />
        </button>
        <button className="add" onClick={() => setCreating(true)} aria-label="สร้างทริปใหม่"><Plus size={18} strokeWidth={3} /></button>
        {open && (
          <ul className="dropdown">
            {myTrips.map((t) => (
              <li key={t.id}>
                <button aria-current={t.id === trip.id} onClick={() => { selectTrip(t.id); setOpen(false) }}>
                  <Plane size={16} /><span>{t.name}</span>{t.id === trip.id && <Check size={16} />}
                </button>
              </li>
            ))}
          </ul>
        )}
      </div>
      {creating && <TripSheet onClose={() => setCreating(false)} />}
    </header>
  )
}
