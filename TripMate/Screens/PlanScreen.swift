import SwiftUI
import TripMateCore

/// Figma หน้า 9, 15–21
struct PlanScreen: View {
    @Environment(AppModel.self) private var app
    @State private var day = 0
    @State private var editing: Activity?
    @State private var deleting: Activity?

    var body: some View {
        if let trip = app.trip { content(trip) } else { NoTrip() }
    }

    private func content(_ trip: Trip) -> some View {
        let list = trip.activities.filter { day == 0 || $0.day == day }.sorted { ($0.day, $0.time) < ($1.day, $1.time) }
        return VStack(spacing: 14) {
            HStack(spacing: 10) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        chip("ทั้งหมด (\(trip.activities.count))", 0)
                        ForEach(1...trip.dayCount, id: \.self) { chip("Day \($0)", $0) }
                    }
                    .padding(.vertical, 1)
                }
                Button("+ เพิ่ม") { editing = Activity(day: max(1, day)) }
                    .font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                    .padding(.horizontal, 15).frame(height: 36).background(Theme.orange, in: Capsule())
            }
            ForEach(list) { a in card(a, trip) }
            if list.isEmpty {
                EmptyCard(icon: "calendar", title: day == 0 ? "ยังไม่มีแผนเที่ยว" : "Day \(day) ยังว่างอยู่", text: "กด + เพิ่ม เพื่อใส่กิจกรรมแรก")
            }
        }
        .sheet(item: $editing) { ActivitySheet(activity: $0, days: trip.dayCount, tripID: trip.id) }
        .confirmationDialog("ลบกิจกรรมนี้?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), titleVisibility: .visible, presenting: deleting) { a in
            Button("ลบกิจกรรม", role: .destructive) { app.send(.deleteActivity(trip: trip.id, a.id), say: "ลบกิจกรรมแล้ว") }
        } message: { Text($0.title) }
    }

    private func chip(_ title: String, _ value: Int) -> some View {
        Button(title) { day = value }
            .font(.system(size: 14, weight: .bold))
            .foregroundStyle(day == value ? .white : Color(hex: "#56606E"))
            .padding(.horizontal, 14).frame(height: 34)
            .background(day == value ? Theme.navy : .white, in: Capsule())
            .overlay(Capsule().stroke(day == value ? Theme.navy : Color(hex: "#DFDFDF"), lineWidth: 1))
            .accessibilityAddTraits(day == value ? [.isSelected] : [])
    }

    private func card(_ a: Activity, _ trip: Trip) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                Pill(text: "Day \(a.day)", fill: Theme.navy, color: .white)
                Pill(text: a.time, icon: "clock", fill: Color(hex: "#FFEDD5"), color: Theme.rust)
                Spacer()
                Button { editing = a } label: { Image(systemName: "square.and.pencil").frame(width: 38, height: 36) }.accessibilityLabel("แก้ไข \(a.title)")
                Button { deleting = a } label: { Image(systemName: "trash").frame(width: 34, height: 36) }.accessibilityLabel("ลบ \(a.title)")
            }
            .foregroundStyle(Theme.body)
            Text(a.title).font(.system(size: 15, weight: .bold))
            if !a.place.isEmpty { Label(a.place, systemImage: "mappin.circle").small() }
            if !a.note.isEmpty {
                Text("📝 \(a.note)").font(.system(size: 13)).padding(.horizontal, 10).padding(.vertical, 6)
                    .frame(maxWidth: .infinity, alignment: .leading).background(Color(hex: "#F1F3F6"), in: RoundedRectangle(cornerRadius: 8))
            }
        }
        .card()
    }
}

private struct ActivitySheet: View {
    @State var activity: Activity
    var days: Int
    var tripID: UUID
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var tried = false

    private var isNew: Bool { app.trip?.activities.contains { $0.id == activity.id } != true }
    private var time: Binding<Date> {
        Binding {
            let p = activity.time.split(separator: ":").compactMap { Int($0) }
            return Calendar.current.date(bySettingHour: p.first ?? 10, minute: p.last ?? 0, second: 0, of: Date()) ?? Date()
        } set: {
            let c = Calendar.current.dateComponents([.hour, .minute], from: $0)
            activity.time = DayMath.time(c.hour ?? 0, c.minute ?? 0)
        }
    }

    var body: some View {
        SheetScaffold(title: isNew ? "เพิ่มกิจกรรมในแผนเที่ยว" : "แก้ไขกิจกรรม") {
            HStack {
                Picker("วัน", selection: $activity.day) { ForEach(1...max(days, activity.day), id: \.self) { Text("Day \($0)").tag($0) } }
                    .pickerStyle(.menu).labelsHidden().tint(Theme.link)
                Spacer()
                DatePicker("เวลา", selection: time, displayedComponents: .hourAndMinute).labelsHidden()
            }
            FormField(label: "ชื่อกิจกรรม", text: $activity.title, error: tried && activity.title.trimmed.isEmpty ? "ใส่ชื่อกิจกรรม" : nil)
            FormField(label: "สถานที่", text: $activity.place)
            FormField(label: "หมายเหตุเพิ่มเติม", text: $activity.note)
            Button(isNew ? "เพิ่มกิจกรรม" : "บันทึก") {
                tried = true
                var a = activity
                a.title = String(a.title.trimmed.prefix(120)); a.place = String(a.place.trimmed.prefix(200)); a.note = String(a.note.trimmed.prefix(500))
                guard !a.title.isEmpty else { return }
                app.send(.saveActivity(trip: tripID, a), say: isNew ? "เพิ่มกิจกรรมแล้ว" : "บันทึกแล้ว")
                dismiss()
            }
            .buttonStyle(.main(.orange))
        }
    }
}
