import CoreImage.CIFilterBuiltins
import SwiftUI
import TripMateCore
import UniformTypeIdentifiers

/// Figma หน้า 12
struct ProfileScreen: View {
    @Environment(AppModel.self) private var app
    @Binding var page: MainView.ProfilePage
    @State private var showQR = false

    var body: some View {
        if let me = app.me { content(me) }
    }

    private func content(_ me: Profile) -> some View {
        let net = app.trips.reduce(0) { sum, t in sum + (t.balances().first { $0.id == t.me(me.id)?.id }?.net ?? 0) }
        let friends = Set(app.trips.flatMap(\.members).filter { $0.userID != me.id }.map { $0.userID ?? $0.id }).count
        return VStack(spacing: 0) {
            // สีหัวใต้นาฬิกา ให้เต็มแม้เลื่อนหน้าจอ
            Color.clear.frame(height: 0).background(Theme.header, ignoresSafeAreaEdges: .top)
            ScrollView { details(me, net, friends) }.scrollBounceBehavior(.basedOnSize)
        }
    }

    private func details(_ me: Profile, _ net: Int, _ friends: Int) -> some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("โปรไฟล์ของฉัน").font(.system(size: 19, weight: .bold)).accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button { page = .settings } label: {
                        Image(systemName: "pencil").font(.system(size: 17, weight: .bold)).frame(width: 40, height: 40)
                            .background(.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 10))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(.white.opacity(0.7), lineWidth: 1))
                    }
                    .accessibilityLabel("แก้ไขโปรไฟล์")
                }
                HStack(spacing: 14) {
                    AvatarView(text: Name.monogram(me.name), color: Color(hex: me.color), size: 60).overlay(Circle().stroke(.white, lineWidth: 2))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(me.name).font(.system(size: 18, weight: .bold))
                        Text(me.email).font(.system(size: 14))
                    }
                }
                Text(me.bio.isEmpty ? "ยังไม่ได้ใส่คำอธิบาย" : me.bio).font(.system(size: 14))
            }
            .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 52)
            .frame(maxWidth: .infinity, alignment: .leading)
            .headerBackground(radius: 28)

            VStack(spacing: 14) {
                HStack {
                    stat("\(app.trips.count)", "ทริปทั้งหมด", Theme.ink)
                    Divider()
                    stat("\(friends)", "เพื่อนร่วมทริป", Theme.ink)
                    Divider()
                    stat(Money.baht(net, sign: true), "ยอดสุทธิรวม", Theme.net(net))
                }
                .fixedSize(horizontal: false, vertical: true)
                .card(padding: 12)
                if let trip = app.trip, let mine = app.myMember, let row = trip.balances().first(where: { $0.id == mine.id }) { tripCard(trip, row) }
                ListCard {
                    link("แก้ไขข้อมูลส่วนตัว", "person", .blue, nil, .settings)
                    Divider()
                    link("ช่องทางรับเงิน & PromptPay", "wallet.pass", .orange, me.promptPay.map(PromptPay.mask) ?? "ยังไม่ตั้งค่า", .finance)
                    Divider()
                    link("ทริปของฉันทั้งหมด", "airplane", .green, "\(app.trips.count) ทริป", .finance)
                    Divider()
                    link("ความปลอดภัย & การแจ้งเตือน", "shield", .blue, nil, .settings)
                    Divider()
                    Button { Task { await app.signOut() } } label: {
                        Row(title: "ออกจากระบบ (Log Out)", icon: "rectangle.portrait.and.arrow.right", tone: .red, color: Color(hex: "#DC2626")) { EmptyView() }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20).padding(.top, -42).padding(.bottom, 20)
        }
    }

    private func stat(_ value: String, _ label: String, _ color: Color) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.system(size: 17, weight: .bold)).foregroundStyle(color).minimumScaleFactor(0.6).lineLimit(1)
            Text(label).small()
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func tripCard(_ trip: Trip, _ row: Balance) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text(trip.name).heading()
                HStack { Pill(text: trip.code); Pill.green("\(row.net.formatted(.number.locale(Locale(identifier: "en_US")))) satang") }
            }
            HStack(spacing: 8) {
                VStack(alignment: .leading) { Text("จ่ายสำรองแล้ว").small(); Text(Money.baht(row.paid)).font(.system(size: 17, weight: .bold)) }.box()
                VStack(alignment: .leading) { Text("ส่วนแบ่งของฉัน").small(); Text(Money.baht(row.share)).font(.system(size: 17, weight: .bold)) }.box()
            }
            HStack(spacing: 8) {
                Button { showQR = true } label: { Label("แสดง QR PromptPay", systemImage: "qrcode").lineLimit(1).minimumScaleFactor(0.7) }.buttonStyle(.main(.orange))
                Button { UIPasteboard.general.string = app.shareText(trip); app.say("คัดลอกข้อความเชิญแล้ว") } label: { Label("คัดลอกลิงก์", systemImage: "doc.on.doc").lineLimit(1).minimumScaleFactor(0.7) }.buttonStyle(.main(.outline))
            }
        }
        .card()
        .sheet(isPresented: $showQR) { QRSheet(amount: max(0, row.net)) }
    }

    private func link(_ title: String, _ icon: String, _ tone: Tile.Tone, _ tag: String?, _ to: MainView.ProfilePage) -> some View {
        Button { page = to } label: {
            Row(title: title, icon: icon, tone: tone) {
                if let tag { Pill(text: tag) }
                Chevron()
            }
        }
        .buttonStyle(.plain)
    }
}

private struct CSVFile: Transferable {
    var trips: [Trip]
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { (file: CSVFile) in Data(CSV.export(file.trips).utf8) }
            .suggestedFileName("tripmate-expenses.csv")
    }
}

/// Figma หน้า 23
struct SettingsScreen: View {
    var back: () -> Void
    @Environment(AppModel.self) private var app
    @State private var draft: Profile?
    @State private var changingPassword = false
    @State private var deletingAccount = false
    private let colors = [("#FF7A00", "ส้ม"), ("#1B2A4C", "กรมท่า"), ("#0D9488", "เขียวทีล"), ("#4F46E5", "ม่วง")]

    var body: some View {
        VStack(spacing: 0) {
            BackHeader(title: "ตั้งค่า & โปรไฟล์", back: back)
            ScrollView {
                VStack(spacing: 14) {
                    if let me = app.me {
                        editor(me, Binding(get: { draft ?? me }, set: { draft = $0 }))
                        ListCard(title: "การแจ้งเตือน & แอป", trailing: "PREFS") {
                            toggle("แจ้งเมื่อเพื่อนเพิ่มค่าใช้จ่าย", \.notifyBill)
                            Divider()
                            toggle("แจ้งเมื่อมีการโอนเงิน", \.notifySummary)
                            Divider()
                            toggle("ซ่อนยอดหนี้ในหน้าแชร์สาธารณะ", \.hideDebt)
                            Divider()
                            Row(title: "สกุลเงินหลัก") { Pill(text: "THB ฿") }
                            Divider()
                            Row(title: "ภาษา") { Pill(text: "ไทย") }
                        }
                        ListCard(title: "ความปลอดภัย", trailing: "SECURITY") {
                            if !app.isDemo {
                                Button { changingPassword = true } label: { Row(title: "เปลี่ยนรหัสผ่าน", icon: "shield") { Chevron() } }.buttonStyle(.plain)
                                Divider()
                            }
                            ShareLink(item: CSVFile(trips: app.trips), preview: SharePreview("ประวัติค่าใช้จ่าย TripMate")) {
                                Row(title: "ส่งออกประวัติค่าใช้จ่าย (CSV)", icon: "doc.on.doc", tone: .green) { Chevron() }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    Button { Task { await app.signOut() } } label: { Label("ออกจากระบบ (Log Out)", systemImage: "rectangle.portrait.and.arrow.right") }.buttonStyle(.main(.dangerSoft))
                    if !app.isDemo {
                        Button("ลบบัญชี") { deletingAccount = true }.font(.system(size: 14, weight: .bold)).foregroundStyle(Theme.minus).frame(minHeight: 40)
                    }
                    Text("TripMate v1.2.0 • Integer Satang Engine").small()
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .sheet(isPresented: $changingPassword) { PasswordSheet() }
        .sheet(isPresented: $deletingAccount) { DeleteAccountSheet() }
    }

    private func editor(_ me: Profile, _ p: Binding<Profile>) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                AvatarView(text: Name.monogram(p.wrappedValue.name), color: Color(hex: p.wrappedValue.color), size: 58)
                VStack(alignment: .leading, spacing: 6) {
                    Text("สีพื้นหลังรูปโปรไฟล์").font(.system(size: 14, weight: .bold))
                    HStack(spacing: 8) {
                        ForEach(colors, id: \.0) { hex, name in
                            Button { p.wrappedValue.color = hex } label: {
                                Circle().fill(Color(hex: hex)).padding(4).overlay(Circle().stroke(p.wrappedValue.color == hex ? Theme.ink : .clear, lineWidth: 2)).frame(width: 36, height: 36)
                            }
                            .accessibilityLabel(name).accessibilityAddTraits(p.wrappedValue.color == hex ? [.isSelected] : [])
                        }
                    }
                }
            }
            FormField(label: "ชื่อที่แสดง", text: p.name, error: p.wrappedValue.name.trimmed.isEmpty ? "ใส่ชื่อที่แสดง" : nil)
            FormField(label: "คำอธิบายสั้นๆ", text: p.bio)
            VStack(alignment: .leading, spacing: 5) {
                Text("อีเมล").font(.system(size: 14, weight: .semibold))
                Text(me.email).font(.system(size: 16)).foregroundStyle(Theme.body).padding(.horizontal, 13)
                    .frame(maxWidth: .infinity, minHeight: 46, alignment: .leading).background(Theme.soft, in: RoundedRectangle(cornerRadius: 12))
            }
            Button("บันทึกการเปลี่ยนแปลง") {
                var new = me // เริ่มจากของล่าสุด จะได้ไม่ทับสวิตช์ที่เพิ่งเปลี่ยน
                new.name = String(p.wrappedValue.name.trimmed.prefix(60)); new.bio = String(p.wrappedValue.bio.trimmed.prefix(200)); new.color = p.wrappedValue.color
                app.send(.profile(new), say: "บันทึกการเปลี่ยนแปลงแล้ว")
                draft = nil
            }
            .buttonStyle(.main(.orange))
            .disabled(p.wrappedValue.name.trimmed.isEmpty)
        }
        .card()
    }

    private func toggle(_ title: String, _ key: WritableKeyPath<Preferences, Bool>) -> some View { PrefToggle(title: title, key: key) }
}

struct PrefToggle: View {
    var title: String
    var key: WritableKeyPath<Preferences, Bool>
    @Environment(AppModel.self) private var app

    var body: some View {
        Toggle(isOn: Binding {
            app.me?.prefs[keyPath: key] ?? false
        } set: { on in
            guard var me = app.me else { return }
            me.prefs[keyPath: key] = on
            app.send(.profile(me))
        }) { Text(title).font(.system(size: 14, weight: .bold)) }
            .tint(Theme.orange)
            .padding(.horizontal, 14).frame(minHeight: 52)
    }
}

private struct PasswordSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var old = ""
    @State private var new = ""
    @State private var confirm = ""
    @State private var tried = false

    var body: some View {
        SheetScaffold(title: "เปลี่ยนรหัสผ่าน") {
            FormField(label: "รหัสผ่านเดิม", text: $old, secure: true, content: .password)
            FormField(label: "รหัสผ่านใหม่", text: $new, error: tried && new.count < 6 ? "ต้องมีอย่างน้อย 6 ตัวอักษร" : nil, secure: true, content: .newPassword)
            FormField(label: "ยืนยันรหัสผ่านใหม่", text: $confirm, error: tried && confirm != new ? "รหัสผ่านไม่ตรงกัน" : nil, secure: true, content: .newPassword)
            AsyncButton("บันทึกรหัสผ่านใหม่") {
                tried = true
                guard new.count >= 6, confirm == new, let server = app.server, let email = app.me?.email else { return }
                do { try await server.signIn(email: email, password: old) } catch AppError.message { throw AppError.message("รหัสผ่านเดิมไม่ถูกต้อง") }
                try await server.setPassword(new)
                app.say("เปลี่ยนรหัสผ่านแล้ว")
                dismiss()
            }
        }
    }
}

private struct DeleteAccountSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SheetScaffold(title: "ลบบัญชีถาวร?") {
            Text("โปรไฟล์และทริปที่มีคุณคนเดียวจะถูกลบ กู้คืนไม่ได้ ทริปที่มีเพื่อนอยู่จะยังเหลือชื่อคุณในบิลเพื่อให้ยอดของเพื่อนไม่เพี้ยน").font(.system(size: 15))
            AsyncButton("ลบบัญชีของฉัน", kind: .danger) { try await app.deleteAccount() }
            Button("ยกเลิก") { dismiss() }.buttonStyle(.main(.soft))
        }
    }
}

/// Figma หน้า 24
struct FinanceScreen: View {
    enum Open: String, Identifiable { case qr, number, account; var id: String { rawValue } }
    var back: () -> Void
    var openTrip: (UUID) -> Void
    @Environment(AppModel.self) private var app
    @State private var open: Open?

    var body: some View {
        VStack(spacing: 0) {
            BackHeader(title: "การเงิน & ทริปของฉัน", back: back)
            ScrollView {
                if let me = app.me {
                    VStack(spacing: 14) {
                        promptPay(me)
                        accounts(me)
                        ListCard(title: "การตั้งค่าหารเงิน", trailing: "PREFERENCES") {
                            PrefToggle(title: "แสดง QR อัตโนมัติตอนสรุปยอดหนี้", key: \.autoQr)
                            Divider()
                            Row(title: "ความแม่นยำการหารเงิน") { Pill(text: "Integer Satang (×100)") }
                        }
                        ListCard(title: "ประวัติทริปทั้งหมด", trailing: "\(app.trips.count) ทริป") {
                            ForEach(app.trips) { t in
                                if t.id != app.trips.first?.id { Divider() }
                                history(t, me)
                            }
                        }
                    }
                    .padding(20)
                }
            }
        }
        .sheet(item: $open) { which in
            switch which {
            case .qr: QRSheet(amount: 0)
            case .number: SheetScaffold(title: "ตั้งค่าพร้อมเพย์") { PromptPayForm(done: { open = nil }) }
            case .account: AccountSheet()
            }
        }
    }

    private func promptPay(_ me: Profile) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack { Label("PromptPay", systemImage: "qrcode").font(.system(size: 17, weight: .bold)); Spacer(); Pill.solid("หลัก (Primary)") }
            Text(me.promptPay.map(PromptPay.mask) ?? "ยังไม่ได้ตั้งค่า").font(.system(size: 25, weight: .bold))
            Text("ชื่อบัญชี: \(Name.short(me.name))").font(.system(size: 13)).foregroundStyle(Theme.yellow)
            HStack(spacing: 8) {
                Button { open = .qr } label: { Label("ดู QR Code", systemImage: "qrcode") }
                Button {
                    if let n = me.promptPay { UIPasteboard.general.string = n; app.say("คัดลอกเลขพร้อมเพย์แล้ว") } else { open = .number }
                } label: { Label("คัดลอกเลข", systemImage: "doc.on.doc") }
            }
            .buttonStyle(.main(.glass))
        }
        .heroCard()
    }

    private func accounts(_ me: Profile) -> some View {
        ListCard(title: "บัญชีรับเงินอื่น") {
            ForEach(me.banks) { b in
                HStack(spacing: 10) {
                    Text(String(b.bank.prefix(1)).uppercased()).font(.system(size: 15, weight: .bold)).foregroundStyle(Color(hex: "#15803D"))
                        .frame(width: 36, height: 36).background(Color(hex: "#DCFCE7"), in: RoundedRectangle(cornerRadius: 10)).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("\(b.bank) •••• \(b.last4)").font(.system(size: 15, weight: .bold))
                        Text(b.holder).small()
                    }
                    Spacer()
                    Button {
                        var new = me
                        new.banks.removeAll { $0.id == b.id }
                        app.send(.profile(new), say: "ลบบัญชีแล้ว")
                    } label: { Image(systemName: "trash").foregroundStyle(Theme.body).frame(width: 40, height: 40) }
                        .accessibilityLabel("ลบบัญชี \(b.bank)")
                }
                .padding(.horizontal, 14).padding(.vertical, 6)
                Divider()
            }
            HStack(spacing: 8) {
                Button("+ เพิ่มบัญชีธนาคาร") { open = .account }.frame(maxWidth: .infinity, minHeight: 46)
                Button("ตั้งค่า PromptPay") { open = .number }.frame(maxWidth: .infinity, minHeight: 46)
            }
            .font(.system(size: 14, weight: .bold)).foregroundStyle(Theme.link)
        }
    }

    private func history(_ t: Trip, _ me: Profile) -> some View {
        let net = t.balances().first { $0.id == t.me(me.id)?.id }?.net ?? 0
        return Button { openTrip(t.id) } label: {
            HStack {
                VStack(alignment: .leading, spacing: 5) {
                    Text(t.name).font(.system(size: 14, weight: .bold)).multilineTextAlignment(.leading)
                    HStack { Pill(text: t.code); Text("\(t.members.count) คน • \(DayMath.monthYear(t.start))").small() }
                }
                Spacer(minLength: 4)
                VStack(alignment: .trailing, spacing: 5) {
                    Text(Money.baht(net, sign: true)).font(.system(size: 15, weight: .bold)).foregroundStyle(Theme.net(net))
                    t.isCleared ? Pill.green("เคลียร์แล้ว") : Pill.amber("กำลังดำเนินการ")
                }
                .fixedSize()
            }
            .padding(.horizontal, 14).padding(.vertical, 10).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct PromptPayForm: View {
    var done: () -> Void
    @Environment(AppModel.self) private var app
    @State private var number = ""
    @State private var error: String?

    var body: some View {
        FormField(label: "เบอร์มือถือหรือเลขบัตรประชาชน", text: $number, error: error, keyboard: .numberPad)
            .onAppear { number = app.me?.promptPay ?? "" }
            .onChange(of: number) { error = nil }
        Text("ใช้สร้าง QR รับเงิน เพื่อนในทริปจะไม่เห็นเลขนี้นอกจากคุณเปิด QR ให้ดู").small()
        Button("บันทึก") {
            guard let n = PromptPay.clean(number), var me = app.me else { error = "ใส่เบอร์มือถือ 10 หลัก หรือเลขบัตรประชาชน 13 หลัก"; return }
            me.promptPay = n
            app.send(.profile(me))
            done()
        }
        .buttonStyle(.main(.orange))
    }
}

private struct AccountSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var bank = ""
    @State private var last4 = ""
    @State private var holder = ""
    @State private var tried = false

    var body: some View {
        let okDigits = last4.count == 4 && last4.allSatisfy { $0.isASCII && $0.isNumber }
        SheetScaffold(title: "เพิ่มบัญชีรับเงิน") {
            FormField(label: "ธนาคาร", text: $bank, error: tried && bank.trimmed.isEmpty ? "ใส่ชื่อธนาคาร" : nil)
            FormField(label: "เลขบัญชี 4 ตัวท้าย", text: $last4, error: tried && !okDigits ? "ใส่ตัวเลข 4 ตัว" : nil, keyboard: .numberPad)
            FormField(label: "ชื่อบัญชี", text: $holder, error: tried && holder.trimmed.isEmpty ? "ใส่ชื่อบัญชี" : nil)
            Button("เพิ่มบัญชี") {
                tried = true
                guard var me = app.me, okDigits, !bank.trimmed.isEmpty, !holder.trimmed.isEmpty else { return }
                me.banks.append(BankAccount(bank: String(bank.trimmed.prefix(40)), last4: last4, holder: String(holder.trimmed.prefix(60))))
                app.send(.profile(me), say: "เพิ่มบัญชีแล้ว")
                dismiss()
            }
            .buttonStyle(.main(.orange))
        }
        .onAppear { if holder.isEmpty { holder = Name.short(app.me?.name ?? "") } }
    }
}

struct QRSheet: View {
    /// สตางค์, 0 = ให้ผู้โอนใส่ยอดเอง
    var amount: Int
    @Environment(AppModel.self) private var app

    var body: some View {
        SheetScaffold(title: "QR พร้อมเพย์") {
            if let me = app.me, let number = me.promptPay {
                let image = Self.qr(PromptPay.payload(number, satang: amount))
                VStack(spacing: 4) {
                    image.interpolation(.none).resizable().scaledToFit().frame(width: 220, height: 220).padding(10)
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.line, lineWidth: 1))
                        .accessibilityLabel("QR พร้อมเพย์สำหรับรับเงิน")
                    Text(Name.short(me.name)).font(.system(size: 16, weight: .bold))
                    Text(PromptPay.mask(number)).small()
                    if amount > 0 { Text(Money.baht(amount)).font(.system(size: 25, weight: .bold)) } else { Text("ผู้โอนใส่จำนวนเงินเอง").small() }
                    Text("ก่อนโอน ให้เพื่อนเช็กชื่อผู้รับในแอปธนาคารทุกครั้ง").small().multilineTextAlignment(.center).padding(.top, 6)
                }
                .frame(maxWidth: .infinity)
                ShareLink(item: image, preview: SharePreview("QR พร้อมเพย์", image: image)) { Label("ส่งรูป QR ให้เพื่อน", systemImage: "square.and.arrow.up") }
                    .buttonStyle(.main(.blue))
            } else {
                PromptPayForm(done: {})
            }
        }
    }

    static func qr(_ text: String) -> Image {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 12, y: 12)),
              let cg = CIContext().createCGImage(output, from: output.extent) else { return Image(systemName: "qrcode") }
        return Image(uiImage: UIImage(cgImage: cg))
    }
}
