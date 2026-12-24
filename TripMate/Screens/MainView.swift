import SwiftUI
import TripMateCore

struct MainView: View {
    enum Tab: String, CaseIterable {
        case trip = "ทริป", plan = "แผนเที่ยว", money = "การเงิน", stay = "ที่พัก", profile = "โปรไฟล์"
        var icon: String {
            switch self {
            case .trip: "safari"
            case .plan: "calendar"
            case .money: "wallet.pass"
            case .stay: "building.2"
            case .profile: "person"
            }
        }
    }
    enum ProfilePage { case home, settings, finance }

    @Environment(AppModel.self) private var app
    @State private var tab = Tab.trip
    @State private var profilePage = ProfilePage.home
    @State private var joining = false

    var body: some View {
        VStack(spacing: 0) {
            if tab == .profile {
                switch profilePage {
                case .home: ProfileScreen(page: $profilePage)
                case .settings: SettingsScreen(back: { profilePage = .home })
                case .finance: FinanceScreen(back: { profilePage = .home }, openTrip: { app.select($0); tab = .money })
                }
            } else {
                TripHeader()
                ScrollView {
                    Group {
                        switch tab {
                        case .trip: TripScreen()
                        case .plan: PlanScreen()
                        case .money: MoneyScreen()
                        case .stay: StayScreen()
                        case .profile: EmptyView()
                        }
                    }
                    .padding(20)
                }
                // เปลี่ยนแท็บหรือทริปให้เริ่มจากบนสุด
                .id("\(tab.rawValue)\(app.trip?.id.uuidString ?? "")")
                .refreshable { await app.refresh() }
            }
            tabBar
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .sheet(isPresented: $joining) { JoinSheet(code: app.pendingInvite ?? "") }
        .onAppear { joining = app.pendingInvite != nil }
        .onChange(of: joining) { _, open in if !open { app.pendingInvite = nil } }
    }

    private var tabBar: some View {
        HStack(spacing: 0) {
            ForEach(Tab.allCases, id: \.self) { t in
                Button {
                    if tab == t { profilePage = .home }
                    tab = t
                } label: {
                    VStack(spacing: 2) {
                        Image(systemName: t.icon).font(.system(size: 21)).frame(height: 26)
                        Text(t.rawValue).font(.system(size: 12, weight: .bold))
                    }
                    .foregroundStyle(tab == t ? Color(hex: "#D95F00") : Color(hex: "#6B7480"))
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(t.rawValue)
                .accessibilityAddTraits(tab == t ? [.isSelected] : [])
            }
        }
        .padding(.top, 6)
        .background { Color.white.ignoresSafeArea(edges: .bottom) }
        .overlay(alignment: .top) { Divider() }
    }
}

struct TripHeader: View {
    @Environment(AppModel.self) private var app
    @State private var creating = false

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                AvatarView(text: Name.initial(app.me?.name ?? ""), color: .white.opacity(0.22), size: 34)
                VStack(alignment: .leading, spacing: 0) {
                    Text(app.me?.name ?? "").font(.system(size: 15, weight: .bold))
                    Text(app.isDemo ? "โหมดตัวอย่าง ข้อมูลไม่ถูกบันทึก" : app.me?.email ?? "").font(.system(size: 12))
                }
                .lineLimit(1)
                Spacer(minLength: 4)
                Button { Task { await app.signOut() } } label: { Label("ออกจากระบบ", systemImage: "rectangle.portrait.and.arrow.right") }
                    .font(.system(size: 13, weight: .bold))
                    .padding(.horizontal, 11).frame(height: 36)
                    .background(.white.opacity(0.18), in: Capsule())
                    .overlay(Capsule().stroke(.white.opacity(0.75), lineWidth: 1))
                    .fixedSize()
            }
            HStack(spacing: 8) {
                Menu {
                    ForEach(app.trips) { t in
                        Button { app.select(t.id) } label: {
                            if t.id == app.trip?.id { Label(t.name, systemImage: "checkmark") } else { Text(t.name) }
                        }
                    }
                } label: {
                    HStack(spacing: 9) {
                        Image(systemName: "airplane")
                        Text(app.trip?.name ?? "ยังไม่มีทริป").font(.system(size: 16, weight: .bold)).lineLimit(1)
                        Spacer(minLength: 2)
                        Image(systemName: "chevron.down").font(.system(size: 14, weight: .bold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 11).frame(height: 42)
                    .background(.white.opacity(0.2), in: RoundedRectangle(cornerRadius: 9))
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(.white.opacity(0.55), lineWidth: 1))
                }
                .disabled(app.trips.isEmpty)
                .accessibilityLabel("เลือกทริป ตอนนี้คือ \(app.trip?.name ?? "ยังไม่มีทริป")")
                Button { creating = true } label: {
                    Image(systemName: "plus").font(.system(size: 17, weight: .bold)).frame(width: 42, height: 42)
                        .background(Theme.orange, in: RoundedRectangle(cornerRadius: 9))
                }
                .accessibilityLabel("สร้างทริปใหม่")
            }
        }
        .padding(.horizontal, 20).padding(.top, 6).padding(.bottom, 12)
        .headerBackground()
        .sheet(isPresented: $creating) { TripSheet() }
    }
}
