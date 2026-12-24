// สร้างข้อความ QR พร้อมเพย์ตามมาตรฐาน EMVCo
const field = (id, value) => id + String(value.length).padStart(2, '0') + value

function crc16(text) {
  let crc = 0xffff
  for (const ch of text) {
    crc ^= ch.charCodeAt(0) << 8
    for (let i = 0; i < 8; i++) crc = (crc & 0x8000 ? (crc << 1) ^ 0x1021 : crc << 1) & 0xffff
  }
  return crc.toString(16).toUpperCase().padStart(4, '0')
}

/** รับเบอร์มือถือ 10 หลัก หรือเลขบัตรประชาชน 13 หลัก คืนตัวเลขล้วน หรือ null */
export function cleanPromptPay(text) {
  const n = String(text).replace(/[\s-]/g, '')
  return /^0\d{9}$/.test(n) || /^\d{13}$/.test(n) ? n : null
}

export function promptPayPayload(number, satang) {
  const account =
    number.length === 10 ? field('01', '0066' + number.slice(1)) : field('02', number)
  const body =
    field('00', '01') +
    field('01', satang ? '12' : '11') +
    field('29', field('00', 'A000000677010111') + account) +
    field('58', 'TH') +
    field('53', '764') +
    (satang ? field('54', `${Math.floor(satang / 100)}.${String(satang % 100).padStart(2, '0')}`) : '') +
    '6304'
  return body + crc16(body)
}

/** 0812345689 -> 08X-XXX-XX89 */
export const maskPromptPay = (n) =>
  n.length === 10 ? `${n.slice(0, 2)}X-XXX-XX${n.slice(-2)}` : `X-XXXX-XXXXX-${n.slice(-3, -1)}-${n.slice(-1)}`
