import { useEffect, useRef, useState } from 'react'
import { Building2, CalendarDays, Compass, Plane, User, Wallet } from 'lucide-react'
import { invite, useStore } from './store.jsx'
import { go, useRoute } from './ui.jsx'
import { Forgot, Landing, Login, Register } from './screens/Auth.jsx'
import TripHeader from './screens/TripHeader.jsx'
import Trip, { JoinSheet } from './screens/Trip.jsx'
import Plan from './screens/Plan.jsx'
import Money from './screens/Money.jsx'
import Stay from './screens/Stay.jsx'
import Profile from './screens/Profile.jsx'
import Settings from './screens/Settings.jsx'
import Finance from './screens/Finance.jsx'

const PUBLIC = { '/': Landing, '/register': Register, '/login': Login, '/forgot': Forgot }
const PRIVATE = {
  '/trip': Trip, '/plan': Plan, '/money': Money, '/stay': Stay,
  '/profile': Profile, '/settings': Settings, '/finance': Finance,
}
const TABS = [
  ['/trip', 'ทริป', Compass],
  ['/plan', 'แผนเที่ยว', CalendarDays],
  ['/money', 'การเงิน', Wallet],
  ['/stay', 'ที่พัก', Building2],
  ['/profile', 'โปรไฟล์', User],
]

export default function App() {
  const { me, phase, toast, enter, logout } = useStore()
  const route = useRoute()
  const [joining, setJoining] = useState(null)
  const scroller = useRef(null)
  const target = me ? (PRIVATE[route] ? route : '/trip') : PUBLIC[route] ? route : '/'

  // ลิงก์เชิญ #/join/รหัส จำรหัสไว้ก่อน แล้วเปิดเมื่อเข้าสู่ระบบ
  useEffect(() => {
    const code = /^\/join\/([A-Za-z0-9]{4,12})$/.exec(route)?.[1]
    if (code) invite.set(code.toUpperCase())
    if (!me) return
    const saved = invite.get()
    invite.set(null)
    if (saved) setJoining(saved)
  }, [route, !me]) // eslint-disable-line
  useEffect(() => {
    if (phase === 'launching' || phase === 'failed') return // ยังไม่รู้ว่าเข้าสู่ระบบอยู่ไหม
    if (target !== route) location.replace('#' + target)
  }, [target, route, phase])
  useEffect(() => {
    scroller.current?.scrollTo(0, 0)
  }, [target])

  const Screen = me ? PRIVATE[target] : PUBLIC[target]
  const withTripHeader = ['/trip', '/plan', '/money', '/stay'].includes(target)
  const activeTab = ['/settings', '/finance'].includes(target) ? '/profile' : target

  if (phase === 'launching' || phase === 'failed')
    return (
      <div className="phone splash" role="status">
        <span className="logo"><Plane size={34} strokeWidth={1.7} /></span>
        {phase === 'launching' ? <p>กำลังโหลดทริปของคุณ</p> : <>
          <p>ต่อเซิร์ฟเวอร์ไม่ได้ เช็กอินเทอร์เน็ตแล้วลองใหม่</p>
          <button className="btn primary" onClick={enter}>ลองใหม่</button>
          <button className="btn soft" onClick={logout}>ออกจากระบบ</button>
        </>}
      </div>
    )
  return (
    <div className="phone">
      {me && withTripHeader && <TripHeader />}
      <div className="scroll" ref={scroller}>
        <Screen key={target} />
      </div>
      {me && (
        <nav className="tabs" aria-label="เมนูหลัก">
          {TABS.map(([path, label, Icon]) => (
            <button key={path} aria-current={activeTab === path ? 'page' : undefined} onClick={() => go(path)}>
              <Icon size={25} strokeWidth={1.7} />
              {label}
            </button>
          ))}
        </nav>
      )}
      <div className="toast-area" role="status">{toast && <div className="toast">{toast}</div>}</div>
      <div id="sheets" />
      {me && joining && <JoinSheet code={joining} onClose={() => setJoining(null)} />}
    </div>
  )
}
