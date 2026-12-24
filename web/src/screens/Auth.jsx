import { useState } from 'react'
import { ArrowRight, Building2, CalendarDays, Check, Plane, ShieldCheck, Wallet } from 'lucide-react'
import { invite, useStore } from '../store.jsx'
import { BackHeader, Field, Submit, go, useForm } from '../ui.jsx'

const isEmail = (s) => /^\S+@\S+\.\S+$/.test(s.trim())
const FEATURES = [
  [CalendarDays, 'blue', '1. แผนเที่ยวรายวันร่วมกัน', 'เพิ่ม แก้ไข และจัดเวลาสถานที่ท่องเที่ยวแบบเรียลไทม์'],
  [Wallet, 'orange', '2. หารเงินหน่วยสตางค์ + Greedy Algorithm', 'คำนวณจำนวนเต็มแม่นยำ 100% ลดจำนวนครั้งที่ต้องโอน'],
  [Building2, 'green', '3. โหวตที่พักจบในลิงก์เดียว', 'เปรียบเทียบราคาต่อคืนและโหวตโรงแรมที่ทุกคนถูกใจ'],
]

export function Landing() {
  const { enterDemo } = useStore()
  const [saved, setSaved] = useState(invite.get)
  const f = useForm({ code: saved || '' })
  const keep = (e) => {
    e.preventDefault()
    const code = f.values.code.trim().toUpperCase()
    if (!f.check({ code: !/^[A-Z0-9]{4,12}$/.test(code) && 'ใส่รหัสเชิญ เป็นตัวอักษรอังกฤษกับตัวเลข' })) return
    invite.set(code)
    setSaved(code)
  }
  return (
    <>
      <header className="head landing-head">
        <div className="between">
          <div className="brand">
            <span className="logo"><Plane size={28} strokeWidth={1.7} /></span>
            <div><strong>TripMate</strong><small>GROUP TRIP & SPLIT APP</small></div>
          </div>
          <button className="glass" onClick={enterDemo}>Guest Mode</button>
        </div>
        <h1>วางแผนทริปกับเพื่อน & <em>หารเงินเป๊ะระดับสตางค์</em></h1>
      </header>
      <main className="page">
        <div className="card stack">
          <button className="btn primary big" onClick={() => go('/register')}>สมัครสมาชิกใหม่ (Register) <ArrowRight size={18} /></button>
          <button className="btn tint big" onClick={() => go('/login')}>เข้าสู่ระบบ (Log In)</button>
        </div>
        <form className="card" onSubmit={keep} noValidate>
          <div className="inline-form">
            <Field label="มีรหัสเชิญเข้าทริปจากเพื่อน?" placeholder="กรอกรหัสเชิญ" autoCapitalize="characters" {...f.bind('code')} />
            <button className="btn blue">ใช้รหัสนี้</button>
          </div>
          {saved && <p className="notice ok" role="status">จำรหัส <strong>{saved}</strong> ไว้แล้ว สมัครหรือเข้าสู่ระบบ แล้วจะเปิดทริปให้เลย</p>}
        </form>
        <h2 className="section">ฟีเจอร์หลักของ TRIPMATE</h2>
        {FEATURES.map(([Icon, tone, title, text]) => (
          <div className="card feature" key={title}>
            <span className={'tile ' + tone}><Icon size={22} /></span>
            <div><h3>{title}</h3><p className="muted">{text}</p></div>
          </div>
        ))}
      </main>
    </>
  )
}

export function Register() {
  const { server, enter } = useStore()
  const [waiting, setWaiting] = useState(null)
  const f = useForm({ name: '', email: '', password: '', confirm: '' })
  const submit = (e) => {
    e.preventDefault()
    const v = f.values
    if (!f.check({
      name: !v.name.trim() && 'ใส่ชื่อที่จะแสดงในทริป',
      email: !isEmail(v.email) && 'รูปแบบอีเมลไม่ถูกต้อง',
      password: v.password.length < 6 && 'ต้องมีอย่างน้อย 6 ตัวอักษร',
      confirm: v.confirm !== v.password && 'รหัสผ่านไม่ตรงกัน',
    })) return
    const email = v.email.trim()
    f.run(async () => ((await server.signUp({ name: v.name.trim(), email, password: v.password })) ? enter() : setWaiting(email)))
  }
  if (waiting) return <ConfirmEmail email={waiting} onBack={() => setWaiting(null)} />
  return (
    <>
      <BackHeader round title="สมัครสมาชิกใหม่" to="/" />
      <main className="page">
        <form className="stack wide" onSubmit={submit} noValidate>
          <div><h2 className="title">สร้างบัญชี TripMate</h2><p className="muted">เริ่มต้นวางแผนทริปและหารค่าใช้จ่ายกับกลุ่มเพื่อน</p></div>
          <Field label="ชื่อที่แสดงในทริป (Display Name)*" autoComplete="nickname" maxLength={60} {...f.bind('name')} />
          <Field label="อีเมล (Email)*" type="email" autoComplete="email" {...f.bind('email')} />
          <Field label="รหัสผ่าน (Password อย่างน้อย 6 ตัวอักษร)*" type="password" autoComplete="new-password" {...f.bind('password')} />
          <Field label="ยืนยันรหัสผ่าน (Confirm Password)*" type="password" autoComplete="new-password" {...f.bind('confirm')} />
          <Submit form={f} className="primary big">สมัครสมาชิกและเข้าใช้งาน</Submit>
          <p className="center muted">มีบัญชีอยู่แล้ว? <button type="button" className="link" onClick={() => go('/login')}>เข้าสู่ระบบ (Login)</button></p>
        </form>
      </main>
    </>
  )
}

function ConfirmEmail({ email, onBack }) {
  const { server, enter, say } = useStore()
  const f = useForm({ code: '' })
  const submit = (e) => {
    e.preventDefault()
    const code = f.values.code.trim()
    if (f.check({ code: !code && 'ใส่รหัสจากอีเมล' })) f.run(async () => { await server.verify(email, code, 'signup'); await enter() }, 'code')
  }
  return (
    <>
      <BackHeader round title="ยืนยันอีเมล" onBack={onBack} />
      <main className="page">
        <form className="stack wide" onSubmit={submit} noValidate>
          <div><h2 className="title">ยืนยันอีเมลของคุณ</h2><p className="muted">เราส่งรหัสไปที่ {email} แล้ว ถ้าไม่เจอลองดูในจดหมายขยะ</p></div>
          <Field label="รหัสยืนยัน" inputMode="numeric" autoComplete="one-time-code" {...f.bind('code')} />
          <Submit form={f} className="primary big">ยืนยัน</Submit>
          <button type="button" className="link accent center" disabled={f.busy} onClick={() => f.run(async () => { await server.resendSignUp(email); say('ส่งรหัสใหม่แล้ว') })}>ส่งรหัสอีกครั้ง</button>
        </form>
      </main>
    </>
  )
}

export function Login() {
  const { server, enter } = useStore()
  const [unconfirmed, setUnconfirmed] = useState(null)
  const f = useForm({ email: '', password: '' })
  const submit = (e) => {
    e.preventDefault()
    if (!f.check({ email: !isEmail(f.values.email) && 'รูปแบบอีเมลไม่ถูกต้อง', password: !f.values.password && 'ใส่รหัสผ่าน' })) return
    const email = f.values.email.trim()
    f.run(async () => {
      try {
        await server.signIn(email, f.values.password)
      } catch (e) {
        // สมัครไว้แต่ปิดหน้าไปก่อนใส่รหัส ส่งรหัสใหม่แล้วพาไปหน้ายืนยัน
        if (e.message !== 'ยังไม่ได้ยืนยันอีเมล') throw e
        await server.resendSignUp(email)
        return setUnconfirmed(email)
      }
      await enter()
    }, 'password')
  }
  if (unconfirmed) return <ConfirmEmail email={unconfirmed} onBack={() => setUnconfirmed(null)} />
  return (
    <>
      <BackHeader round title="เข้าสู่ระบบ" to="/" />
      <main className="page">
        <form className="stack wide" onSubmit={submit} noValidate>
          <div className="brand dark">
            <span className="logo"><Plane size={28} strokeWidth={1.7} /></span>
            <div><h2 className="title">ยินดีต้อนรับกลับมา</h2><p className="muted">เข้าสู่ระบบเพื่อจัดการทริปและยอดค่าใช้จ่าย</p></div>
          </div>
          <Field label="อีเมล (Email)" type="email" autoComplete="username" {...f.bind('email')} />
          <Field label="รหัสผ่าน (Password)" type="password" autoComplete="current-password" {...f.bind('password')} />
          <button type="button" className="link right" onClick={() => go('/forgot')}>ลืมรหัสผ่าน? (Forgot password)</button>
          <Submit form={f} className="blue big">เข้าสู่ระบบ</Submit>
          <p className="center muted">ยังไม่มีบัญชี TripMate? <button type="button" className="link accent" onClick={() => go('/register')}>สมัครสมาชิกใหม่ (Register)</button></p>
        </form>
      </main>
    </>
  )
}

export function Forgot() {
  const { server, enter, say } = useStore()
  const [step, setStep] = useState('email')
  const f = useForm({ email: '', otp: '', password: '', confirm: '' })
  const v = f.values
  const email = v.email.trim()

  const submit = (e) => {
    e.preventDefault()
    if (step === 'email') {
      if (f.check({ email: !isEmail(email) && 'รูปแบบอีเมลไม่ถูกต้อง' })) f.run(async () => { await server.requestReset(email); setStep('otp') }, 'email')
    } else if (step === 'otp') {
      if (f.check({ otp: !v.otp.trim() && 'ใส่รหัสจากอีเมล' })) f.run(async () => { await server.verify(email, v.otp.trim(), 'recovery'); setStep('password') }, 'otp')
    } else {
      if (!f.check({
        password: v.password.length < 6 && 'ต้องมีอย่างน้อย 6 ตัวอักษร',
        confirm: v.confirm !== v.password && 'รหัสผ่านไม่ตรงกัน',
      })) return
      f.run(async () => { await server.setPassword(v.password); setStep('done') }, 'password')
    }
  }
  // ผ่าน OTP แล้วจะมีเซสชันอยู่ ถ้าไม่เข้าใช้ต่อต้องล้างทิ้ง
  const leave = () => { if (step === 'password' || step === 'done') server.signOut(); go('/login') }
  const at = { email: 1, otp: 2, password: 2, done: 3 }[step]
  return (
    <>
      <BackHeader round title="ลืมรหัสผ่าน" onBack={leave} />
      <main className="page">
        <ol className="steps">
          {['ระบุอีเมล', 'OTP & รหัสใหม่', 'สำเร็จ'].map((s, i) => (
            <li key={s} className={i < at ? 'on' : ''} aria-current={i + 1 === at ? 'step' : undefined}><b>{i + 1}</b>{s}</li>
          ))}
        </ol>
        {step === 'done' ? (
          <div className="card stack success">
            <span className="tile green round"><Check size={26} strokeWidth={3} /></span>
            <h2 className="title">เปลี่ยนรหัสผ่านสำเร็จ!</h2>
            <p>ระบบได้อัปเดตรหัสใหม่สำหรับบัญชี {email} เรียบร้อยแล้ว คุณสามารถใช้รหัสผ่านใหม่เข้าสู่ระบบได้ทันที</p>
            <button className="btn primary" onClick={leave}>ไปหน้าเข้าสู่ระบบ (Login) <ArrowRight size={18} /></button>
            <button className="btn blue" onClick={enter}>เข้าสู่ระบบอัตโนมัติทันที</button>
          </div>
        ) : (
          <form className="stack wide" onSubmit={submit} noValidate>
            <div className="brand dark">
              <span className="tile orange"><ShieldCheck size={22} /></span>
              <div>
                <h2 className="title">รีเซ็ตรหัสผ่านของคุณ</h2>
                {step === 'email' && <p className="muted">กรอกอีเมลที่ใช้สมัครสมาชิก เราจะส่งรหัสยืนยัน OTP ไปให้</p>}
              </div>
            </div>
            {step === 'email' && <>
              <Field key="e" label="อีเมลที่ลงทะเบียน (Registered Email)*" type="email" autoComplete="email" {...f.bind('email')} />
              <Submit form={f} className="primary big">ส่งรหัสยืนยัน (OTP) <ArrowRight size={18} /></Submit>
            </>}
            {step === 'otp' && <>
              <p className="notice">ถ้า <strong>{email}</strong> มีบัญชีอยู่ จะได้รับรหัสในไม่กี่นาที ถ้าไม่เจอลองดูในจดหมายขยะ</p>
              <button type="button" className="link accent right" disabled={f.busy} onClick={() => f.run(async () => { await server.requestReset(email); say('ส่งรหัสใหม่แล้ว') }, 'otp')}>ส่งรหัส OTP อีกครั้ง</button>
              <Field key="o" label="รหัสยืนยัน OTP *" inputMode="numeric" autoComplete="one-time-code" {...f.bind('otp')} />
              <Submit form={f} className="primary big">ยืนยัน</Submit>
            </>}
            {step === 'password' && <>
              <Field key="p" label="รหัสผ่านใหม่ (New Password) *" type="password" autoComplete="new-password" {...f.bind('password')} />
              <div className="strength"><i style={{ width: Math.min(100, (v.password.length / 6) * 100) + '%' }} /><span>อย่างน้อย 6 ตัวอักษร</span></div>
              <Field key="c" label="ยืนยันรหัสผ่านใหม่ (Confirm Password) *" type="password" autoComplete="new-password" {...f.bind('confirm')} />
              <Submit form={f} className="primary big">บันทึกรหัสผ่านใหม่</Submit>
            </>}
          </form>
        )}
      </main>
    </>
  )
}
