import SwiftUI
import TripMateCore

/// สีจาก Figma
enum Theme {
    static let ink = Color(hex: "#0F172A")
    static let body = Color(hex: "#475569")
    static let line = Color(hex: "#E3E8F0")
    static let page = Color(hex: "#F5F8FC")
    static let orange = Color(hex: "#FF7A00")
    static let rust = Color(hex: "#C2410C")
    static let blue = Color(hex: "#3A7BD5")
    static let link = Color(hex: "#1D4ED8")
    static let navy = Color(hex: "#1B2A4C")
    static let yellow = Color(hex: "#FDE047")
    static let plus = Color(hex: "#047857")
    static let minus = Color(hex: "#B91C1C")
    static let soft = Color(hex: "#EEF2F6")
    static let header = LinearGradient(colors: [Color(hex: "#00D2FF"), Color(hex: "#3A7BD5")], startPoint: .leading, endPoint: UnitPoint(x: 1, y: 0.7))
    static let hero = LinearGradient(colors: [Color(hex: "#2563EB"), Color(hex: "#1D4ED8"), Color(hex: "#1E3A8A")], startPoint: .leading, endPoint: UnitPoint(x: 1, y: 0.7))

    static func net(_ satang: Int) -> Color { satang > 0 ? plus : satang < 0 ? minus : ink }
}

extension Color {
    init(hex: String) {
        let v = UInt32(hex.dropFirst(), radix: 16) ?? 0
        self.init(red: Double(v >> 16 & 0xFF) / 255, green: Double(v >> 8 & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
}

struct MainButtonStyle: ButtonStyle {
    enum Kind { case orange, blue, tint, soft, green, danger, dangerSoft, outline, glass }
    var kind: Kind
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 12)
        return configuration.label
            .font(.system(size: 15, weight: .bold))
            .multilineTextAlignment(.center)
            .foregroundStyle(text)
            .padding(.horizontal, 10).padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(fill, in: shape)
            .overlay(shape.stroke(border, lineWidth: 1))
            .contentShape(shape)
            .opacity(configuration.isPressed ? 0.8 : isEnabled ? 1 : 0.55)
    }

    private var fill: Color {
        switch kind {
        case .orange: Theme.orange
        case .blue: Theme.blue
        case .tint: Color(hex: "#EAF3FF")
        case .soft: Theme.soft
        case .green: Theme.plus
        case .danger: Color(hex: "#DC2626")
        case .dangerSoft: Color(hex: "#FEF2F2")
        case .outline: .white
        case .glass: .white.opacity(0.15)
        }
    }
    private var text: Color {
        switch kind {
        case .orange, .blue, .green, .danger, .glass: .white
        case .tint: Theme.link
        case .soft, .outline: Theme.ink
        case .dangerSoft: Color(hex: "#DC2626")
        }
    }
    private var border: Color {
        switch kind {
        case .outline: Color(hex: "#CBD5E1")
        case .dangerSoft: Color(hex: "#FECACA")
        case .glass: .white.opacity(0.5)
        default: .clear
        }
    }
}

extension ButtonStyle where Self == MainButtonStyle {
    static func main(_ kind: MainButtonStyle.Kind) -> MainButtonStyle { MainButtonStyle(kind: kind) }
}

extension View {
    func card(padding: CGFloat = 14, stroke: Color = Theme.line) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.white, in: RoundedRectangle(cornerRadius: 16))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(stroke, lineWidth: 1))
            .shadow(color: Theme.ink.opacity(0.06), radius: 3, y: 3)
    }

    func box() -> some View {
        self.padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(hex: "#F8FAFC"), in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.line, lineWidth: 1))
    }

    /// แถบสีฟ้าด้านบน ยาวขึ้นไปใต้นาฬิกา
    func headerBackground(radius: CGFloat = 0) -> some View {
        self.foregroundStyle(.white)
            .shadow(color: Color(hex: "#002D5F").opacity(0.35), radius: 1.5, y: 1)
            .background {
                UnevenRoundedRectangle(bottomLeadingRadius: radius, bottomTrailingRadius: radius)
                    .fill(Theme.header)
                    .ignoresSafeArea(edges: .top)
            }
    }

    func heroCard() -> some View {
        self.padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .foregroundStyle(.white)
            .background(Theme.hero, in: RoundedRectangle(cornerRadius: 14))
    }

    func small() -> some View { font(.system(size: 13)).foregroundStyle(Theme.body) }
    func heading() -> some View { font(.system(size: 16, weight: .bold)).accessibilityAddTraits(.isHeader) }
}
