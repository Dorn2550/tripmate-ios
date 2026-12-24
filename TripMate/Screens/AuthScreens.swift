import SwiftUI
import TripMateCore

/// Figma หน้า 1–7
struct AuthFlow: View {
    enum Page { case landing, register, login, forgot }
    @State private var page = Page.landing

    var body: some View {
        Group {
            switch page {
            case .landing: Landing(page: $page)
            case .register: Register(page: $page)
            case .login: Login(page: $page)
            case .forgot: Forgot(page: $page)
            }
        }
        .animation(.snappy, value: page)
    }
}

private struct Logo: View {
    var body: some View {
        Image(systemName: "airplane")
            .font(.system(size: 22, weight: .semibold)).rotationEffect(.degrees(-45))
            .foregroundStyle(.white).frame(width: 46, height: 46)
            .background(Theme.orange, in: RoundedRectangle(cornerRadius: 13))
            .accessibilityHidden(true)
    }
}

private struct Landing: View {
    @Environment(AppModel.self) private var app
    @Binding var page: AuthFlow.Page
    @State private var code = ""
    @State private var error: String?

    private let features: [(String, Tile.Tone, String, String)] = [
        ("calendar", .blue, "1. แผนเที่ยวรายวันร่วมกัน", "เพิ่ม แก้ไข และจัดเวลาสถานที่ท่องเที่ยวแบบเรียลไทม์"),
        ("wallet.pass", .orange, "2. หารเงินหน่วยสตางค์ + Greedy Algorithm", "คำนวณจำนวนเต็มแม่นยำ 100% ลดจำนวนครั้งที่ต้องโอน"),
        ("building.2", .green, "3. โหวตที่พักจบในลิงก์เดียว", "เปรียบเทียบราคาต่อคืนและโหวตโรงแรมที่ทุกคนถูกใจ"),
    ]

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    Logo()
                    VStack(alignment: .leading, spacing: 0) {
                        Text("TripMate").font(.system(size: 22, weight: .bold))
                        Text("GROUP TRIP & SPLIT APP").font(.system(size: 11, weight: .bold)).foregroundStyle(Theme.yellow)
                    }
                    Spacer()
                    Button("Guest Mode") { Task { await app.enterDemo() } }
                        .font(.system(size: 13, weight: .bold))
                        .padding(.horizontal, 12).frame(height: 36)
                        .background(.white.opacity(0.18), in: Capsule())
                        .overlay(Capsule().stroke(.white.opacity(0.75), lineWidth: 1))
                }
                (Text("วางแผนทริปกับเพื่อน & ") + Text("หารเงินเป๊ะระดับสตางค์").foregroundColor(Theme.yellow))
                    .font(.system(size: 18, weight: .bold))
            }
            .padding(.horizontal, 20).padding(.top, 14).padding(.bottom, 24)
            .headerBackground(radius: 36)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(spacing: 12) {
                        Button("สมัครสมาชิกใหม่ (Register) →") { page = .register }.buttonStyle(.main(.orange))
                        Button("เข้าสู่ระบบ (Log In)") { page = .login }.buttonStyle(.main(.tint))
                    }
                    .card()
                    VStack(alignment: .leading, spacing: 10) {
                        FormField(label: "มีรหัสเชิญเข้าทริปจากเพื่อน?", text: $code, error: error, placeholder: "กรอกรหัสเชิญ เช่น OSAKA26")
                            .onChange(of: code) { error = nil }
                        Button("ใช้รหัสนี้") {
                            guard !code.trimmed.isEmpty else { error = "ใส่รหัสเชิญก่อน"; return }
                            app.pendingInvite = code.trimmed.uppercased()
                            app.say("เข้าสู่ระบบแล้วแอปจะเปิดทริปนี้ให้")
                            page = .login
                        }
                        .buttonStyle(.main(.blue))
                    }
                    .card()
                    Text("ฟีเจอร์หลักของ TRIPMATE").font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.body)
                    ForEach(features, id: \.0) { icon, tone, title, text in
                        HStack(spacing: 12) {
                            Tile(icon: icon, tone: tone)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(title).font(.system(size: 15, weight: .bold))
                                Text(text).small()
                            }
                        }
                        .card()
                    }
                }
                .padding(20)
            }
        }
    }
}

private struct AuthPage<Content: View>: View {
    var title: String
    var back: () -> Void
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            BackHeader(title: title, rounded: true, back: back)
            ScrollView { VStack(alignment: .leading, spacing: 16) { content }.padding(24) }
                .scrollDismissesKeyboard(.interactively)
        }
    }
}

private struct NeedServer: View {
    var body: some View {
        Text("ยังไม่ได้ตั้งค่าเซิร์ฟเวอร์ใน Config.swift ตอนนี้ลองได้ด้วย Guest Mode ที่หน้าแรก")
            .font(.system(size: 14)).padding(12).frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(hex: "#FFF7ED"), in: RoundedRectangle(cornerRadius: 12))
    }
}

private struct Register: View {
    @Environment(AppModel.self) private var app
    @Binding var page: AuthFlow.Page
    @State private var name = ""
    @State private var email = ""
    @State private var password = ""
    @State private var confirm = ""
    @State private var code = ""
    @State private var waitingForCode = false
    @State private var tried = false

    var body: some View {
        AuthPage(title: "สมัครสมาชิกใหม่", back: { page = .landing }) {
            if let server = app.server {
                if waitingForCode {
                    Text("ยืนยันอีเมลของคุณ").font(.system(size: 20, weight: .bold))
                    Text("เราส่งรหัสไปที่ \(email.trimmed) แล้ว ถ้าไม่เจอลองดูในจดหมายขยะ").small()
                    FormField(label: "รหัสยืนยัน", text: $code, keyboard: .numberPad, content: .oneTimeCode)
                    AsyncButton("ยืนยัน") {
                        try await server.verify(email: email.trimmed, code: code.trimmed, kind: .signup)
                        await app.enter()
                    }
                } else {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("สร้างบัญชี TripMate").font(.system(size: 20, weight: .bold))
                        Text("เริ่มต้นวางแผนทริปและหารค่าใช้จ่ายกับกลุ่มเพื่อน").small()
                    }
                    FormField(label: "ชื่อที่แสดงในทริป (Display Name)*", text: $name, error: check(name.trimmed.isEmpty, "ใส่ชื่อที่จะแสดงในทริป"), content: .nickname)
                    FormField(label: "อีเมล (Email)*", text: $email, error: check(!email.trimmed.isEmail, "รูปแบบอีเมลไม่ถูกต้อง"), keyboard: .emailAddress, content: .username)
                    FormField(label: "รหัสผ่าน (Password อย่างน้อย 6 ตัวอักษร)*", text: $password, error: check(password.count < 6, "ต้องมีอย่างน้อย 6 ตัวอักษร"), secure: true, content: .newPassword)
                    FormField(label: "ยืนยันรหัสผ่าน (Confirm Password)*", text: $confirm, error: check(confirm != password, "รหัสผ่านไม่ตรงกัน"), secure: true, content: .newPassword)
                    AsyncButton("สมัครสมาชิกและเข้าใช้งาน") {
                        tried = true
                        guard !name.trimmed.isEmpty, email.trimmed.isEmail, password.count >= 6, confirm == password else { return }
                        if try await server.signUp(name: String(name.trimmed.prefix(60)), email: email.trimmed, password: password) { await app.enter() } else { waitingForCode = true }
                    }
                }
            } else { NeedServer() }
            HStack(spacing: 4) {
                Text("มีบัญชีอยู่แล้ว?").small()
                Button("เข้าสู่ระบบ (Login)") { page = .login }.font(.system(size: 14, weight: .bold)).foregroundStyle(Theme.link)
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func check(_ bad: Bool, _ message: String) -> String? { tried && bad ? message : nil }
}

private struct Login: View {
    @Environment(AppModel.self) private var app
    @Binding var page: AuthFlow.Page
    @State private var email = ""
    @State private var password = ""
    @State private var tried = false

    var body: some View {
        AuthPage(title: "เข้าสู่ระบบ", back: { page = .landing }) {
            HStack(spacing: 10) {
                Logo()
                VStack(alignment: .leading, spacing: 2) {
                    Text("ยินดีต้อนรับกลับมา").font(.system(size: 20, weight: .bold))
                    Text("เข้าสู่ระบบเพื่อจัดการทริปและยอดค่าใช้จ่าย").small()
                }
            }
            if let server = app.server {
                FormField(label: "อีเมล (Email)", text: $email, error: tried && !email.trimmed.isEmail ? "รูปแบบอีเมลไม่ถูกต้อง" : nil, keyboard: .emailAddress, content: .username)
                FormField(label: "รหัสผ่าน (Password)", text: $password, error: tried && password.isEmpty ? "ใส่รหัสผ่าน" : nil, secure: true, content: .password)
                Button("ลืมรหัสผ่าน? (Forgot password)") { page = .forgot }
                    .font(.system(size: 14, weight: .bold)).frame(maxWidth: .infinity, alignment: .trailing)
                AsyncButton("เข้าสู่ระบบ", kind: .blue) {
                    tried = true
                    guard email.trimmed.isEmail, !password.isEmpty else { return }
                    try await server.signIn(email: email.trimmed, password: password)
                    await app.enter()
                }
            } else { NeedServer() }
            HStack(spacing: 4) {
                Text("ยังไม่มีบัญชี TripMate?").small()
                Button("สมัครสมาชิกใหม่ (Register)") { page = .register }.font(.system(size: 14, weight: .bold)).foregroundStyle(Theme.rust)
            }
            .frame(maxWidth: .infinity)
        }
    }
}

private struct Forgot: View {
    enum Step: Int { case email = 1, code, password, done }
    @Environment(AppModel.self) private var app
    @Binding var page: AuthFlow.Page
    @State private var step = Step.email
    @State private var email = ""
    @State private var code = ""
    @State private var password = ""
    @State private var confirm = ""
    @State private var tried = false

    var body: some View {
        AuthPage(title: "ลืมรหัสผ่าน", back: { leave() }) {
            steps
            if let server = app.server { form(server) } else { NeedServer() }
        }
    }

    private var steps: some View {
        let at = [Step.email: 1, .code: 2, .password: 2, .done: 3][step] ?? 1
        return HStack {
            ForEach(Array(["ระบุอีเมล", "OTP & รหัสใหม่", "สำเร็จ"].enumerated()), id: \.offset) { i, name in
                HStack(spacing: 5) {
                    Text("\(i + 1)").font(.system(size: 15, weight: .bold))
                        .foregroundStyle(i < at ? .white : Theme.body)
                        .frame(width: 28, height: 28).background(i < at ? Theme.orange : Color(hex: "#CBD5E1"), in: Circle())
                    Text(name).font(.system(size: 13, weight: .bold)).foregroundStyle(i < at ? Theme.ink : Theme.body)
                }
                if i < 2 { Spacer(minLength: 2) }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("ขั้นที่ \(at) จาก 3")
    }

    @ViewBuilder private func form(_ server: SupabaseBackend) -> some View {
        switch step {
        case .email:
            title("กรอกอีเมลที่ใช้สมัครสมาชิก เราจะส่งรหัสยืนยัน OTP ไปให้")
            FormField(label: "อีเมลที่ลงทะเบียน (Registered Email)*", text: $email, error: tried && !email.trimmed.isEmail ? "รูปแบบอีเมลไม่ถูกต้อง" : nil, keyboard: .emailAddress, content: .username)
            AsyncButton("ส่งรหัสยืนยัน (OTP) →") {
                tried = true
                guard email.trimmed.isEmail else { return }
                try await server.requestReset(email: email.trimmed)
                tried = false
                step = .code
            }
        case .code:
            // ไม่บอกว่าอีเมลนี้มีบัญชีหรือไม่ เพื่อไม่ให้ใครใช้เช็กรายชื่อผู้ใช้
            title("ถ้า \(email.trimmed) มีบัญชีอยู่ จะได้รับรหัสในไม่กี่นาที")
            FormField(label: "รหัสยืนยัน OTP *", text: $code, keyboard: .numberPad, content: .oneTimeCode)
            AsyncButton("ยืนยัน") {
                try await server.verify(email: email.trimmed, code: code.trimmed, kind: .recovery)
                step = .password
            }
            AsyncButton("ส่งรหัส OTP อีกครั้ง", kind: .soft) {
                try await server.requestReset(email: email.trimmed)
                app.say("ส่งรหัสใหม่แล้ว")
            }
        case .password:
            title(nil)
            FormField(label: "รหัสผ่านใหม่ (New Password) *", text: $password, error: tried && password.count < 6 ? "ต้องมีอย่างน้อย 6 ตัวอักษร" : nil, secure: true, content: .newPassword)
            FormField(label: "ยืนยันรหัสผ่านใหม่ (Confirm Password) *", text: $confirm, error: tried && confirm != password ? "รหัสผ่านไม่ตรงกัน" : nil, secure: true, content: .newPassword)
            AsyncButton("บันทึกรหัสผ่านใหม่") {
                tried = true
                guard password.count >= 6, confirm == password else { return }
                try await server.setPassword(password)
                step = .done
            }
        case .done:
            VStack(spacing: 12) {
                Tile(icon: "checkmark", tone: .green)
                Text("เปลี่ยนรหัสผ่านสำเร็จ!").font(.system(size: 19, weight: .bold))
                Text("คุณสามารถใช้รหัสผ่านใหม่เข้าสู่ระบบได้ทันที").small().multilineTextAlignment(.center)
                Button("ไปหน้าเข้าสู่ระบบ (Login) →") { leave() }.buttonStyle(.main(.orange))
                AsyncButton("เข้าสู่ระบบอัตโนมัติทันที", kind: .blue) { await app.enter() }
            }
            .frame(maxWidth: .infinity)
            .card(padding: 20)
        }
    }

    private func title(_ detail: String?) -> some View {
        HStack(spacing: 10) {
            Tile(icon: "lock.shield", tone: .orange)
            VStack(alignment: .leading, spacing: 2) {
                Text("รีเซ็ตรหัสผ่านของคุณ").font(.system(size: 19, weight: .bold))
                if let detail { Text(detail).small() }
            }
        }
    }

    /// ยืนยัน OTP แล้วเท่ากับเข้าสู่ระบบ ถ้ากดออกกลางทางต้องล้างเซสชันนั้น
    private func leave() {
        if step == .password || step == .done { Task { await app.server?.signOut() } }
        page = .login
    }
}
