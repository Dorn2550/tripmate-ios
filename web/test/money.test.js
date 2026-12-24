import test from 'node:test'
import assert from 'node:assert/strict'
import promptpay from 'promptpay-qr'
import { baht, parseBaht, splitEven, balances, settle } from '../src/lib/money.js'
import { promptPayPayload, cleanPromptPay } from '../src/lib/promptpay.js'
import { seed } from '../src/seed.js'

const sum = (a) => a.reduce((x, y) => x + y, 0)

test('แปลงเงินไปกลับ', () => {
  assert.equal(baht(830050), '฿8,300.50')
  assert.equal(baht(-5), '-฿0.05')
  assert.equal(baht(123456789, { sign: true }), '+฿1,234,567.89')
  assert.equal(parseBaht('3,500.5'), 350050)
  assert.equal(parseBaht('1.15'), 115)
  for (const bad of ['', '0', '-5', '1.234', 'abc', '1e5']) assert.equal(parseBaht(bad), null)
})

test('หารแล้วรวมกลับได้เท่าเดิม', () => {
  for (let a = 1; a < 3000; a += 7)
    for (let n = 1; n <= 9; n++) {
      const parts = Object.values(splitEven(a, [...Array(n)].map((_, i) => 'm' + i)))
      assert.equal(sum(parts), a)
      assert.ok(Math.max(...parts) - Math.min(...parts) <= 1)
    }
})

test('ตัวเลขทริปโอซาก้า', () => {
  const trip = seed().trips.find((t) => t.code === 'OSAKA26')
  const rows = balances(trip)
  assert.deepEqual(rows.map((r) => r.share), [207513, 207513, 207512, 207512])
  assert.deepEqual(rows.map((r) => r.net), [272487, 142537, -207512, -207512])
  assert.deepEqual(settle(rows).map((t) => [t.from, t.to, t.amount]), [
    ['pj', 'dorn', 207512],
    ['fah', 'ninja', 142537],
    ['fah', 'dorn', 64975],
  ])
})

test('ทริปเก่าในข้อมูลตัวอย่างเคลียร์ครบ', () => {
  for (const code of ['KYAI26', 'HYAI26'])
    assert.ok(balances(seed().trips.find((t) => t.code === code)).every((r) => r.net === 0))
})

test('greedy เคลียร์หนี้หมดและโอนไม่เกิน n-1 ครั้ง (สุ่ม 2,000 ทริป)', () => {
  let x = 7
  const rnd = (n) => (x = (x * 48271) % 2147483647) % n
  for (let k = 0; k < 2000; k++) {
    const members = [...Array(2 + rnd(8))].map((_, i) => ({ id: 'm' + i }))
    const bills = [...Array(1 + rnd(12))].map(() => {
      const split = members.filter(() => rnd(3)).map((m) => m.id)
      return { amount: 1 + rnd(1e6), payer: members[rnd(members.length)].id, split: split.length ? split : ['m0'] }
    })
    const trip = { members, bills, transfers: [] }
    const plan = settle(balances(trip))
    assert.ok(plan.length < members.length)
    trip.transfers = plan
    assert.ok(balances(trip).every((r) => r.net === 0))
  }
})

test('QR พร้อมเพย์ตรงกับไลบรารีอ้างอิง', () => {
  for (const n of ['0000000000', '0000000089', '0000000000000'])
    for (const s of [0, 422, 207512, 100000])
      assert.equal(promptPayPayload(n, s), promptpay(n, s ? { amount: s / 100 } : {}))
  assert.equal(cleanPromptPay('000-000-0089'), '0000000089')
  assert.equal(cleanPromptPay('12345'), null)
})
