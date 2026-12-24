import SwiftUI
import TripMateCore

/// Figma หน้า 11
struct StayScreen: View {
    @Environment(AppModel.self) private var app
    @State private var editing: Hotel?

    var body: some View {
        if let trip = app.trip, let mine = app.myMember { content(trip, mine) } else { NoTrip() }
    }

    private func content(_ trip: Trip, _ mine: Member) -> some View {
        let best = trip.hotels.map(\.votes.count).max() ?? 0
        return VStack(spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text("โหวตเลือกที่พัก (\(trip.hotels.count))").heading()
                    Text("เลือกโรงแรมที่ถูกใจที่สุดสำหรับทริปนี้").small()
                }
                Spacer(minLength: 6)
                Button("+ เพิ่ม") { editing = Hotel(name: "", price: 0) }
                    .font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                    .padding(.horizontal, 15).frame(height: 36).background(Theme.orange, in: Capsule())
            }
            ForEach(trip.hotels) { h in card(h, trip, mine, top: best > 0 && h.votes.count == best) }
            if trip.hotels.isEmpty { EmptyCard(icon: "building.2", title: "ยังไม่มีที่พักให้โหวต", text: "กด + เพิ่ม เพื่อใส่โรงแรมที่สนใจ แล้วให้ทุกคนช่วยเลือก") }
        }
        .sheet(item: $editing) { HotelSheet(hotel: $0, tripID: trip.id) }
    }

    private func card(_ h: Hotel, _ trip: Trip, _ mine: Member, top: Bool) -> some View {
        let voted = h.votes.contains(mine.id)
        let share = Double(h.votes.count) / Double(max(1, trip.members.count))
        let names = trip.members.filter { h.votes.contains($0.id) }.map { Name.short($0.name) }.joined(separator: ", ")
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    if top { Pill.solid("Top Pick", icon: "trophy") }
                    Button { editing = h } label: { Text(h.name).font(.system(size: 16, weight: .bold)).multilineTextAlignment(.leading) }
                        .buttonStyle(.plain).accessibilityHint("แตะเพื่อแก้ไข")
                    (Text(Money.baht(h.price)).bold().foregroundColor(Theme.navy) + Text(" / คืน")).font(.system(size: 14)).foregroundStyle(Theme.body)
                }
                Spacer(minLength: 6)
                Pill(text: "\(h.votes.count)/\(trip.members.count) โหวต", fill: Color(hex: "#DDE2E8"), color: Theme.ink)
            }
            GeometryReader { g in
                Capsule().fill(Color(hex: "#E6EBF1"))
                Capsule().fill(top ? Theme.orange : Color(hex: "#2B4A8F")).frame(width: g.size.width * share)
            }
            .frame(height: 8).animation(.snappy, value: share).accessibilityHidden(true)
            HStack(alignment: .top) {
                Text("ผู้โหวต: \(names.isEmpty ? "ยังไม่มี" : names)")
                Spacer()
                Text("\(Int((share * 100).rounded()))%")
            }
            .small()
            Button { app.send(.vote(trip: trip.id, hotel: h.id, member: mine.id, on: !voted)) } label: {
                if voted { Label("โหวตแล้ว (แตะเพื่อยกเลิก)", systemImage: "checkmark") } else { Text("👍 โหวตเลือกที่พักนี้") }
            }
            .buttonStyle(.main(voted ? .green : .soft))
        }
        .card(stroke: top ? Theme.orange : Theme.line)
    }
}

private struct HotelSheet: View {
    var hotel: Hotel
    var tripID: UUID
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var price: String
    @State private var tried = false

    init(hotel: Hotel, tripID: UUID) {
        self.hotel = hotel
        self.tripID = tripID
        _name = State(initialValue: hotel.name)
        _price = State(initialValue: hotel.price > 0 ? Money.plain(hotel.price) : "")
    }

    var body: some View {
        let isNew = hotel.price == 0
        SheetScaffold(title: isNew ? "เพิ่มที่พัก" : "แก้ไขที่พัก") {
            FormField(label: "ชื่อที่พัก", text: $name, error: tried && name.trimmed.isEmpty ? "ใส่ชื่อที่พัก" : nil)
            FormField(label: "ราคาต่อคืน (บาท)", text: $price, error: tried && Money.parse(price) == nil ? "ใส่ราคา เช่น 3650" : nil, keyboard: .decimalPad)
            Button(isNew ? "เพิ่มที่พัก" : "บันทึก") {
                tried = true
                guard let satang = Money.parse(price), !name.trimmed.isEmpty else { return }
                var h = app.trip?.hotels.first { $0.id == hotel.id } ?? hotel // ใช้ผลโหวตล่าสุด
                h.name = String(name.trimmed.prefix(120)); h.price = satang
                app.send(.saveHotel(trip: tripID, h), say: isNew ? "เพิ่มที่พักแล้ว" : "บันทึกแล้ว")
                dismiss()
            }
            .buttonStyle(.main(.orange))
            if !isNew {
                Button("ลบที่พักนี้") { app.send(.deleteHotel(trip: tripID, hotel.id), say: "ลบที่พักแล้ว"); dismiss() }.buttonStyle(.main(.dangerSoft))
            }
        }
    }
}
