import { useEffect, useId, useRef, useState } from 'react'
import { createPortal } from 'react-dom'
import { ArrowLeft, Check, Eye, EyeOff, X } from 'lucide-react'

export const go = (path) => {
  location.hash = path
}

export function useRoute() {
  const read = () => location.hash.replace(/^#/, '') || '/'
  const [route, setRoute] = useState(read)
  useEffect(() => {
    const on = () => setRoute(read())
    addEventListener('hashchange', on)
    return () => removeEventListener('hashchange', on)
  }, [])
  return route
}

export function Field({ label, error, hint, hideLabel, ...props }) {
  const id = useId()
  const [show, setShow] = useState(false)
  const secret = props.type === 'password'
  return (
    <div className="field">
      <label htmlFor={id} className={hideLabel ? 'sr' : undefined}>{label}</label>
      <div className="control">
        <input
          id={id}
          {...props}
          type={secret && show ? 'text' : props.type || 'text'}
          placeholder={props.placeholder ?? (hideLabel ? label : undefined)}
          aria-invalid={!!error}
          aria-describedby={error || hint ? id + 'h' : undefined}
        />
        {secret && (
          <button type="button" className="eye" onClick={() => setShow(!show)} aria-label={show ? 'ซ่อนรหัสผ่าน' : 'แสดงรหัสผ่าน'}>
            {show ? <EyeOff size={20} /> : <Eye size={20} />}
          </button>
        )}
      </div>
      {(error || hint) && <p id={id + 'h'} className={error ? 'error' : 'hint'} role={error ? 'alert' : undefined}>{error || hint}</p>}
    </div>
  )
}

/** ใช้กับฟอร์มทุกอัน: เก็บค่า ตรวจ และล้างข้อผิดพลาดเมื่อพิมพ์ใหม่ */
export function useForm(initial) {
  const [values, setValues] = useState(initial)
  const [errors, setErrors] = useState({})
  const set = (key, value) => {
    setValues((v) => ({ ...v, [key]: value }))
    setErrors((e) => ({ ...e, [key]: undefined }))
  }
  const bind = (key) => ({ value: values[key], error: errors[key], onChange: (e) => set(key, e.target.value) })
  const check = (rules) => {
    const found = Object.fromEntries(Object.entries(rules).filter(([, message]) => message))
    setErrors(found)
    return Object.keys(found).length === 0
  }
  const [busy, setBusy] = useState(false)
  /** ทำงานที่ต้องรอเซิร์ฟเวอร์ ถ้าไม่ผ่านจะแสดงข้อความใต้ช่อง field (ไม่ระบุ = เหนือปุ่ม) */
  const run = async (fn, field = 'form') => {
    if (busy) return
    setBusy(true)
    setErrors({})
    try { await fn() } catch (e) { setErrors({ [field]: e.message }) } finally { setBusy(false) }
  }
  return { values, errors, set, bind, check, run, busy }
}

export const Submit = ({ form, className = 'primary', children }) => (
  <>
    {form.errors.form && <p className="error" role="alert">{form.errors.form}</p>}
    <button className={'btn ' + className} disabled={form.busy} aria-busy={form.busy}>{form.busy ? 'รอสักครู่...' : children}</button>
  </>
)

export function Sheet({ title, onClose, children }) {
  const ref = useRef(null)
  const close = useRef(onClose)
  close.current = onClose
  useEffect(() => {
    const before = document.activeElement
    ref.current.focus()
    const onKey = (e) => {
      if (e.key === 'Escape') close.current()
      if (e.key !== 'Tab') return
      const items = [...ref.current.querySelectorAll('button,input,select,a[href]')].filter((n) => !n.disabled)
      const edge = e.shiftKey ? items[0] : items.at(-1)
      if (document.activeElement === edge || document.activeElement === ref.current && e.shiftKey) {
        e.preventDefault()
        ;(e.shiftKey ? items.at(-1) : items[0]).focus()
      }
    }
    addEventListener('keydown', onKey)
    return () => {
      removeEventListener('keydown', onKey)
      before?.focus?.()
    }
  }, [])
  // วาดไว้ชั้นนอกสุดของจอ จะได้ทับทั้งแถบบนและเมนูล่าง
  return createPortal(
    <div className="overlay" onMouseDown={(e) => e.target === e.currentTarget && onClose()}>
      <div className="sheet" role="dialog" aria-modal="true" aria-label={title} tabIndex={-1} ref={ref}>
        <div className="handle" />
        <div className="sheet-title">
          <h2>{title}</h2>
          <button className="icon-btn" onClick={onClose} aria-label="ปิด"><X size={24} /></button>
        </div>
        {children}
      </div>
    </div>,
    document.getElementById('sheets'),
  )
}

export function Confirm({ title, text, action, onConfirm, onClose }) {
  const f = useForm({})
  return (
    <Sheet title={title} onClose={onClose}>
      <p className="muted">{text}</p>
      <form className="stack" onSubmit={(e) => { e.preventDefault(); f.run(async () => onConfirm()) }}><Submit form={f} className="danger">{action}</Submit></form>
      <button className="btn soft" onClick={onClose}>ยกเลิก</button>
    </Sheet>
  )
}

export function Toggle({ label, checked, onChange }) {
  return (
    <label className="row">
      <span className="grow strong">{label}</span>
      <input type="checkbox" role="switch" className="toggle" checked={checked} onChange={(e) => onChange(e.target.checked)} />
    </label>
  )
}

export function BackHeader({ title, to, onBack = () => go(to), round, extra }) {
  return round ? (
    <header className="head auth-head">
      <button className="back" onClick={onBack}><ArrowLeft size={20} /> กลับ</button>
      <h1>{title}</h1>
    </header>
  ) : (
    <header className="head sub-head">
      <button className="glass square" onClick={onBack} aria-label="กลับ"><ArrowLeft size={18} /></button>
      <h1>{title}</h1>
      {extra}
    </header>
  )
}

export const Avatar = ({ name, color, size = 32, text }) => (
  <span className="avatar" style={{ background: color, width: size, height: size, fontSize: size * 0.42 }} aria-hidden="true">
    {text || initial(name)}
  </span>
)

/** ข้ามสระหน้าไทย เช่น "เมย์" -> "ม" */
export const initial = (name) => (name.trim().match(/[ก-ฮA-Za-z0-9]/)?.[0] || '?').toUpperCase()
/** ตัวย่อบนรูปโปรไฟล์: "ดรณ์ (Dorn)" -> "DR" */
export const monogram = (name) => {
  const nick = name.match(/\((.+)\)/)?.[1] || name
  return initial(nick) + (/^[a-z]+$/i.test(nick) ? (nick.slice(1).match(/[^aeiou]/i)?.[0] || '').toUpperCase() : '')
}
export const shortName = (name) => name.replace(/\s*\(.*\)$/, '')

export const Empty = ({ icon: Icon, title, text, children }) => (
  <div className="card empty">
    <span className="tile blue"><Icon size={22} /></span>
    <h2>{title}</h2>
    <p className="muted">{text}</p>
    {children}
  </div>
)

export const Done = ({ children }) => <span className="pill green"><Check size={12} strokeWidth={3} /> {children}</span>

export async function copyText(text) {
  try {
    await navigator.clipboard.writeText(text)
    return true
  } catch {
    // http ธรรมดาหรือเปิดจากไฟล์ บางเบราว์เซอร์ไม่ให้ใช้ clipboard
    const el = Object.assign(document.createElement('textarea'), { value: text })
    document.body.append(el)
    el.select()
    const ok = document.execCommand('copy')
    el.remove()
    return ok
  }
}
