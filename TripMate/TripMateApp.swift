import Security
import SwiftUI
import TripMateCore

@main
struct TripMateApp: App {
    @State private var app = AppModel(
        server: SupabaseConfig(url: Config.supabaseURL, key: Config.supabaseKey).map { SupabaseBackend(config: $0, store: KeychainStore()) },
        lastTrip: UserDefaults.standard.string(forKey: "trip").flatMap(UUID.init(uuidString:)),
        rememberTrip: { UserDefaults.standard.set($0?.uuidString, forKey: "trip") }
    )

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(app)
                .environment(\.locale, Locale(identifier: "th_TH"))
                .preferredColorScheme(.light) // ดีไซน์มีเฉพาะโหมดสว่าง
                .task { await app.launch() }
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            switch app.phase {
            case .launching:
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            case .launchFailed:
                EmptyCard(icon: "wifi.slash", title: "ต่อเซิร์ฟเวอร์ไม่ได้", text: "เช็กอินเทอร์เน็ตแล้วลองอีกครั้ง") {
                    Button("ลองใหม่") { Task { await app.launch() } }.buttonStyle(.main(.orange))
                    Button("ออกจากระบบ") { Task { await app.signOut() } }.buttonStyle(.main(.soft))
                }
                .padding(20)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .signedOut:
                AuthFlow()
            case .ready:
                MainView()
                    // ซิงก์เฉพาะตอนแอปเปิดอยู่หน้าจอ
                    .task(id: scenePhase) { if scenePhase == .active { await app.poll() } }
            }
        }
        .background { Theme.page.ignoresSafeArea() } // รวมพื้นที่ใต้คีย์บอร์ดด้วย
        .foregroundStyle(Theme.ink)
        .overlay(alignment: .bottom) { Toast(text: app.toast) }
    }
}

struct Toast: View {
    let text: String?
    var body: some View {
        ZStack {
            if let text {
                Text(text)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(Theme.navy, in: RoundedRectangle(cornerRadius: 12))
                    .padding(.horizontal, 20).padding(.bottom, 76)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.snappy, value: text)
        .allowsHitTesting(false)
        .onChange(of: text) { _, new in
            if let new { AccessibilityNotification.Announcement(new).post() }
        }
    }
}

/// เก็บ token ใน Keychain ของเครื่องนี้เท่านั้น
struct KeychainStore: SessionStore {
    private var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "tripmate.session", kSecAttrAccount as String: "session"]
    }

    func load() -> Session? {
        var q = query
        q[kSecReturnData as String] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return nil }
        return try? JSONDecoder().decode(Session.self, from: data)
    }

    func save(_ session: Session?) {
        SecItemDelete(query as CFDictionary)
        guard let session, let data = try? JSONEncoder().encode(session) else { return }
        var q = query
        q[kSecValueData as String] = data
        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(q as CFDictionary, nil)
    }
}
