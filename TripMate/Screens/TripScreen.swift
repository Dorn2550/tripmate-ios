import SwiftUI
import TripMateCore

/// Figma หน้า 8, 13, 14, 22
struct TripScreen: View {
    enum Open: String, Identifiable { case create, edit, join, friend; var id: String { rawValue } }
    @Environment(AppModel.self) private var app
    @State private var open: Open?

    var body: some View {
        VStack(spacing: 14) {
            if let trip = app.trip { content(trip) } else {
                EmptyCard(icon: "safari", title: "ยังไม่มีทริป", text: "สร้างทริปแรก หรือใส่รหัสเชิญที่เพื่อนส่งมา") {
                    Button("+ สร้างทริปใหม่") { open = .create }.buttonStyle(.main(.blue))
                    Button("เข้าร่วมด้วยรหัสเชิญ") { open = .join }.buttonStyle(.main(.soft))
                }
            }
        }
        .sheet(item: $open) { which in
            switch which {
            case .create: TripSheet()
            case .edit: TripSheet(trip: app.trip)
            case .join: JoinSheet()
            case .friend: FriendSheet()
            }
        }
    }

    @ViewBuilder private func content(_ trip: Trip) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Pill.solid("ACTIVE TRIP")
                Spacer()
                Button { open = .edit } label: { Image(systemName: "pencil").font(.system(size: 18, weight: .semibold)).frame(width: 40, height: 32) }
                    .accessibilityLabel("แก้ไขทริป")
            }
            Text(trip.name).font(.system(size: 18, weight: .bold))
            Label(trip.dest, systemImage: "mappin.and.ellipse").font(.system(size: 13))
            Divider().overlay(.white.opacity(0.3)).padding(.vertical, 3)
            HStack {
                Text("\(trip.start) → \(trip.end)").font(.system(size: 14, weight: .bold))
                Spacer()
                Text("รวม \(Money.baht(trip.total))").font(.system(size: 15, weight: .bold)).foregroundStyle(Theme.yellow)
            }
            .minimumScaleFactor(0.8).lineLimit(1)
        }
        .heroCard()

        VStack(spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 0) {
                    Text("รหัสเชิญชวนเพื่อน (INVITE CODE)").small()
                    Text(trip.code).font(.system(size: 21, weight: .bold)).textSelection(.enabled)
                }
                Spacer(minLength: 6)
                ShareLink(item: app.shareText(trip)) {
                    Label("แชร์ลิงก์", systemImage: "square.and.arrow.up").font(.system(size: 15, weight: .bold)).foregroundStyle(Theme.rust)
                        .padding(.horizontal, 12).frame(height: 42)
                        .background(Color(hex: "#FFEDD5"), in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: "#FDBA74"), lineWidth: 1))
                        .fixedSize()
                }
            }
            Divider()
            HStack(spacing: 8) {
                Button("+ สร้างทริปใหม่") { open = .create }.buttonStyle(.main(.blue))
                Button("เข้าร่วมด้วยรหัสอื่น") { open = .join }.buttonStyle(.main(.soft))
            }
        }
        .card()

        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("สมาชิกในทริป (\(trip.members.count) คน)").heading()
                Spacer()
                Button("+ เพิ่มเพื่อน") { open = .friend }.font(.system(size: 14, weight: .bold)).foregroundStyle(Theme.rust)
            }
            ForEach(trip.members) { m in
                HStack(spacing: 10) {
                    AvatarView(text: Name.initial(m.name), color: Color(hex: m.color))
                    VStack(alignment: .leading, spacing: 0) {
                        (Text(m.name) + Text(m.userID == app.me?.id ? " (คุณ)" : "").foregroundColor(Theme.rust)).font(.system(size: 14, weight: .bold))
                        Text(m.userID == nil ? "ยังไม่มีบัญชีในทริปนี้" : m.email).small()
                    }
                    Spacer(minLength: 4)
                    m.role == .owner ? Pill.sky("OWNER") : Pill(text: "MEMBER")
                }
            }
        }
        .card()
    }
}

struct TripSheet: View {
    var trip: Trip?
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var dest: String
    @State private var start: Date
    @State private var end: Date
    @State private var tried = false
    @State private var asking = false

    init(trip: Trip? = nil) {
        self.trip = trip
        let day = 86_400.0
        _name = State(initialValue: trip?.name ?? "")
        _dest = State(initialValue: trip?.dest ?? "")
        _start = State(initialValue: trip.map { DayMath.date($0.start) } ?? Date().addingTimeInterval(14 * day))
        _end = State(initialValue: trip.map { DayMath.date($0.end) } ?? Date().addingTimeInterval(17 * day))
    }

    var body: some View {
        SheetScaffold(title: trip == nil ? "สร้างทริปใหม่" : "แก้ไขทริป") {
            FormField(label: "ชื่อทริป", text: $name, error: tried && name.trimmed.isEmpty ? "ใส่ชื่อทริป" : nil, placeholder: "เช่น ทริปภูเก็ต 4 วัน 3 คืน")
            FormField(label: "จุดหมายปลายทาง", text: $dest, error: tried && dest.trimmed.isEmpty ? "ใส่จุดหมายปลายทาง" : nil, placeholder: "เช่น ภูเก็ต")
            DatePicker("วันไป", selection: $start, displayedComponents: .date)
                .onChange(of: start) { _, new in end = min(max(end, new), new.addingTimeInterval(59 * 86_400)) }
            // ฐานข้อมูลรับทริปยาวได้ไม่เกิน 60 วัน
            DatePicker("วันกลับ", selection: $end, in: start...start.addingTimeInterval(59 * 86_400), displayedComponents: .date)
            AsyncButton(trip == nil ? "สร้างทริปเลย" : "บันทึก") {
                tried = true
                guard !name.trimmed.isEmpty, !dest.trimmed.isEmpty else { return }
                let info = TripInfo(name: String(name.trimmed.prefix(80)), dest: String(dest.trimmed.prefix(120)), start: DayMath.iso(start), end: DayMath.iso(end))
                if let trip { app.send(.editTrip(trip.id, info), say: "บันทึกทริปแล้ว") } else { try await app.createTrip(info) }
                dismiss()
            }
            if let trip, app.me.flatMap({ trip.me($0.id) })?.role == .owner {
                Button("ลบทริป") { asking = true }.buttonStyle(.main(.dangerSoft))
                    .confirmationDialog("ลบทริปนี้?", isPresented: $asking, titleVisibility: .visible) {
                        Button("ลบทริป", role: .destructive) { app.send(.deleteTrip(trip.id), say: "ลบทริปแล้ว"); dismiss() }
                    } message: { Text("แผนเที่ยว บิล และผลโหวตจะหายไปสำหรับทุกคนในทริป กู้คืนไม่ได้") }
            }
        }
    }
}

struct JoinSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var code: String
    @State private var found: TripPreview?
    @State private var claim: UUID?

    init(code: String = "") { _code = State(initialValue: code) }

    var body: some View {
        SheetScaffold(title: "เข้าร่วมทริปด้วยรหัสเชิญ") {
            FormField(label: "รหัสเชิญ", text: $code, placeholder: "กรอกรหัสเชิญ เช่น CNX2026")
                .onChange(of: code) { found = nil; claim = nil }
            if let found {
                VStack(alignment: .leading, spacing: 2) {
                    Text(found.name).font(.system(size: 16, weight: .bold))
                    Text("\(found.dest) • สมาชิก \(found.members) คน").small()
                }
                .box()
                if !found.joined, !found.unclaimed.isEmpty {
                    Text("เพื่อนใส่ชื่อคุณไว้แล้วหรือยัง?").font(.system(size: 14, weight: .bold))
                    Text("เลือกชื่อของคุณเพื่อรับยอดหารเงินเดิมต่อ").small()
                    ForEach(found.unclaimed) { seat in option(seat.name, seat.id) }
                    option("ไม่มีชื่อฉัน เข้าเป็นคนใหม่", nil)
                }
                AsyncButton(found.joined ? "เปิดทริปนี้" : "เข้าร่วมทริป", kind: .blue) {
                    try await app.join(code: code, claim: claim)
                    dismiss()
                }
            } else {
                AsyncButton("ค้นหาทริป", kind: .blue) {
                    guard !code.trimmed.isEmpty else { throw AppError.message("ใส่รหัสเชิญก่อน") }
                    found = try await app.preview(code: code)
                }
            }
        }
    }

    private func option(_ name: String, _ id: UUID?) -> some View {
        Button { claim = id } label: {
            HStack {
                Image(systemName: claim == id ? "largecircle.fill.circle" : "circle").foregroundStyle(Theme.link)
                Text(name).font(.system(size: 15))
                Spacer()
            }
            .box()
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(claim == id ? [.isSelected] : [])
    }
}

private struct FriendSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var error: String?
    private let colors = ["#FF7A00", "#14AE5C", "#40C0E7", "#D4537E", "#7F77DD", "#0D9488"]

    var body: some View {
        SheetScaffold(title: "เพิ่มเพื่อนเข้าทริป") {
            FormField(label: "ชื่อเพื่อน", text: $name, error: error).onChange(of: name) { error = nil }
            Text("ใส่ชื่อไว้หารเงินได้เลย เพื่อนยังไม่ต้องมีบัญชี ถ้าเพื่อนใช้รหัสเชิญทีหลังจะเลือกรับชื่อนี้ได้").small()
            Button("เพิ่มเพื่อน") {
                guard let trip = app.trip else { return }
                let n = String(name.trimmed.prefix(60))
                if n.isEmpty { error = "ใส่ชื่อเพื่อน"; return }
                if trip.members.contains(where: { $0.name == n }) { error = "มีชื่อนี้ในทริปแล้ว"; return }
                app.send(.addMember(trip: trip.id, Member(name: n, color: colors[max(0, trip.members.count - 1) % colors.count])), say: "เพิ่ม \(n) แล้ว")
                dismiss()
            }
            .buttonStyle(.main(.orange))
        }
    }
}
