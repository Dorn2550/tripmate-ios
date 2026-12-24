import SwiftUI
import TripMateCore

/// Figma หน้า 10
struct MoneyScreen: View {
    enum Open: Identifiable {
        case new, edit(Bill), qr(Int)
        var id: String {
            switch self {
            case .new: "new"
            case .edit(let b): b.id.uuidString
            case .qr: "qr"
            }
        }
    }
    @Environment(AppModel.self) private var app
    @State private var open: Open?

    var body: some View {
        if let trip = app.trip, let mine = app.myMember { content(trip, mine) } else { NoTrip() }
    }

    private func content(_ trip: Trip, _ mine: Member) -> some View {
        let rows = trip.balances()
        let my = rows.first { $0.id == mine.id } ?? Balance(id: mine.id)
        return VStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("ค่าใช้จ่ายรวมทั้งทริป (Integer Satang)").font(.system(size: 12))
                        Text(Money.baht(trip.total)).font(.system(size: 26, weight: .bold)).minimumScaleFactor(0.6).lineLimit(1)
                    }
                    Spacer(minLength: 6)
                    Button("+ เพิ่มบิล") { open = .new }.buttonStyle(.main(.orange)).fixedSize()
                }
                Divider().overlay(.white.opacity(0.3))
                HStack(alignment: .top) {
                    stat("คุณจ่ายไป", Money.baht(my.paid), .white)
                    stat("ส่วนแบ่งคุณ", Money.baht(my.share), .white)
                    stat("ยอดสุทธิ", Money.baht(my.net, sign: true), my.net > 0 ? Color(hex: "#86EFAC") : my.net < 0 ? Color(hex: "#FECACA") : .white)
                }
            }
            .heroCard()

            if trip.bills.isEmpty {
                EmptyCard(icon: "doc.text", title: "ยังไม่มีบิล", text: "เพิ่มบิลแรก แล้วแอปจะคิดให้ว่าใครต้องโอนให้ใครเท่าไร")
            } else {
                settlement(trip, my)
                people(trip, rows)
                bills(trip)
            }
        }
        .sheet(item: $open) { which in
            switch which {
            case .new: BillSheet(trip: trip, bill: nil, me: mine.id)
            case .edit(let b): BillSheet(trip: trip, bill: b, me: mine.id)
            case .qr(let amount): QRSheet(amount: amount)
            }
        }
    }

    private func stat(_ label: String, _ value: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label).font(.system(size: 12))
            Text(value).font(.system(size: 14, weight: .bold)).foregroundStyle(color).minimumScaleFactor(0.7).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func name(_ trip: Trip, _ id: UUID) -> String { trip.member(id).map { Name.short($0.name) } ?? "-" }

    private func settlement(_ trip: Trip, _ my: Balance) -> some View {
        let plan = trip.settlement()
        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text("สรุปการโอนเงิน (Greedy Settlement)").heading()
                Text("จับคู่ลูกหนี้สูงสุด ↔ เจ้าหนี้สูงสุด").small()
            }
            if my.net > 0, app.me?.prefs.autoQr == true {
                Button { open = .qr(my.net) } label: { Label("แสดง QR รับเงินของฉัน", systemImage: "qrcode") }.buttonStyle(.main(.tint))
            }
            ForEach(Array(plan.enumerated()), id: \.offset) { _, t in
                VStack(spacing: 9) {
                    HStack(spacing: 7) {
                        tag(name(trip, t.from), "#FECACA", "#991B1B")
                        Image(systemName: "arrow.right").font(.system(size: 13)).foregroundStyle(Theme.body).accessibilityLabel("โอนให้")
                        tag(name(trip, t.to), "#BBF7D0", "#166534")
                        Spacer(minLength: 4)
                        Text(Money.baht(t.amount)).font(.system(size: 17, weight: .bold)).fixedSize()
                    }
                    Button { app.send(.addTransfer(trip: trip.id, t), say: "บันทึกแล้ว \(name(trip, t.from)) โอนให้ \(name(trip, t.to))") } label: {
                        Label("บันทึกว่าโอนแล้ว", systemImage: "checkmark").foregroundStyle(Color(hex: "#166534"))
                    }
                    .buttonStyle(.main(.outline))
                }
                .box()
            }
            if plan.isEmpty { Label("เคลียร์ครบแล้ว ไม่มีใครค้างใคร", systemImage: "checkmark.circle.fill").font(.system(size: 14, weight: .bold)).foregroundStyle(Theme.plus) }
            if !trip.transfers.isEmpty {
                Text("โอนแล้ว (\(trip.transfers.count))").font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.body)
                ForEach(trip.transfers) { t in
                    HStack {
                        Text("\(name(trip, t.from)) → \(name(trip, t.to)) \(Money.baht(t.amount))").font(.system(size: 14))
                        Spacer()
                        Button("ยกเลิก") { app.send(.deleteTransfer(trip: trip.id, t.id), say: "ยกเลิกรายการโอนแล้ว") }.font(.system(size: 14, weight: .bold)).foregroundStyle(Theme.link)
                    }
                }
            }
        }
        .card()
    }

    private func tag(_ text: String, _ fill: String, _ color: String) -> some View {
        Text(text).font(.system(size: 14, weight: .bold)).foregroundStyle(Color(hex: color)).lineLimit(1)
            .padding(.horizontal, 9).padding(.vertical, 2).background(Color(hex: fill), in: RoundedRectangle(cornerRadius: 5))
    }

    private func people(_ trip: Trip, _ rows: [Balance]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("ยอดสุทธิรายบุคคล (จ่ายจริง - ส่วนแบ่ง)").heading()
            ForEach(rows) { r in
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(trip.member(r.id)?.name ?? "-").font(.system(size: 14, weight: .bold))
                        Text("จ่าย \(Money.baht(r.paid)) • หาร \(Money.baht(r.share))").small()
                    }
                    Spacer(minLength: 4)
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(Money.baht(r.net, sign: true)).font(.system(size: 15, weight: .bold))
                        Text(r.net > 0 ? "รอรับคืน" : r.net < 0 ? "ต้องโอนออก" : "เคลียร์แล้ว").font(.system(size: 12, weight: .bold))
                    }
                    .foregroundStyle(Theme.net(r.net)).fixedSize()
                }
                .box()
                .accessibilityElement(children: .combine)
            }
        }
        .card()
    }

    private func bills(_ trip: Trip) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("รายการบิลทั้งหมด (\(trip.bills.count))").heading()
            ForEach(trip.bills) { b in
                if b.id != trip.bills.first?.id { Divider() }
                Button { open = .edit(b) } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(b.title).font(.system(size: 14, weight: .bold)).multilineTextAlignment(.leading)
                            Text("\(trip.member(b.payer)?.name ?? "-") สำรองจ่าย • หาร \(b.split.count) คน").small()
                        }
                        Spacer(minLength: 6)
                        Text(Money.baht(b.amount)).font(.system(size: 17, weight: .bold)).fixedSize()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("แตะเพื่อแก้ไข")
            }
        }
        .card()
    }
}

private struct BillSheet: View {
    var trip: Trip
    var bill: Bill?
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var amount: String
    @State private var payer: UUID
    @State private var split: Set<UUID>
    @State private var tried = false

    init(trip: Trip, bill: Bill?, me: UUID) {
        self.trip = trip
        self.bill = bill
        _title = State(initialValue: bill?.title ?? "")
        _amount = State(initialValue: bill.map { Money.plain($0.amount) } ?? "")
        _payer = State(initialValue: bill?.payer ?? me)
        _split = State(initialValue: Set(bill?.split ?? trip.members.map(\.id)))
    }

    var body: some View {
        let satang = Money.parse(amount)
        SheetScaffold(title: bill == nil ? "เพิ่มบิล" : "แก้ไขบิล") {
            FormField(label: "ชื่อรายการ", text: $title, error: tried && title.trimmed.isEmpty ? "ใส่ชื่อรายการ" : nil, placeholder: "เช่น มื้อเย็น")
            FormField(label: "จำนวนเงิน (บาท)", text: $amount, error: tried && satang == nil ? "ใส่จำนวนเงิน เช่น 350 หรือ 350.50" : nil, keyboard: .decimalPad)
            HStack {
                Text("ใครสำรองจ่าย").font(.system(size: 14, weight: .semibold))
                Spacer()
                Picker("ใครสำรองจ่าย", selection: $payer) { ForEach(trip.members) { Text($0.name).tag($0.id) } }.pickerStyle(.menu).labelsHidden().tint(Theme.link)
            }
            Text("หารกับใครบ้าง").font(.system(size: 14, weight: .semibold))
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: 8)], spacing: 8) {
                ForEach(trip.members) { m in
                    let on = split.contains(m.id)
                    Button { if on { split.remove(m.id) } else { split.insert(m.id) } } label: {
                        HStack {
                            Image(systemName: on ? "checkmark.square.fill" : "square").foregroundStyle(Theme.link)
                            Text(Name.short(m.name)).font(.system(size: 14)).lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .box()
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? [.isSelected] : [])
                }
            }
            if tried, split.isEmpty { ErrorText(text: "เลือกคนหารอย่างน้อย 1 คน") }
            if let satang, !split.isEmpty { Text(perPerson(satang)).small() }
            Button(bill == nil ? "เพิ่มบิล" : "บันทึก") {
                tried = true
                guard let satang, !title.trimmed.isEmpty, !split.isEmpty else { return }
                let b = Bill(id: bill?.id ?? UUID(), title: String(title.trimmed.prefix(120)), amount: satang, payer: payer, split: trip.members.map(\.id).filter(split.contains))
                app.send(.saveBill(trip: trip.id, b), say: bill == nil ? "เพิ่มบิลแล้ว" : "บันทึกบิลแล้ว")
                dismiss()
            }
            .buttonStyle(.main(.orange))
            if let bill {
                Button("ลบบิลนี้") { app.send(.deleteBill(trip: trip.id, bill.id), say: "ลบบิลแล้ว"); dismiss() }.buttonStyle(.main(.dangerSoft))
            }
        }
    }

    private func perPerson(_ satang: Int) -> String {
        let parts = Money.split(satang, into: split.count)
        guard let high = parts.first, let low = parts.last else { return "" }
        return high == low ? "คนละ \(Money.baht(low))" : "คนละ \(Money.baht(low)) (\(satang % split.count) คนแรกจ่าย \(Money.baht(high)))"
    }
}
