import SwiftUI
import TripMateCore

struct Pill: View {
    var text: String
    var icon: String?
    var fill: Color = Theme.soft
    var color: Color = Theme.body

    var body: some View {
        HStack(spacing: 4) {
            if let icon { Image(systemName: icon) }
            Text(text)
        }
        .font(.system(size: 12, weight: .bold))
        .foregroundStyle(color)
        .padding(.horizontal, 9).padding(.vertical, 3)
        .background(fill, in: Capsule())
        .fixedSize()
    }

    static func solid(_ text: String, icon: String? = nil) -> Pill { Pill(text: text, icon: icon, fill: Theme.orange, color: .white) }
    static func green(_ text: String) -> Pill { Pill(text: text, fill: Color(hex: "#DCFCE7"), color: Color(hex: "#166534")) }
    static func amber(_ text: String) -> Pill { Pill(text: text, fill: Color(hex: "#FFEDD5"), color: Theme.rust) }
    static func sky(_ text: String) -> Pill { Pill(text: text, fill: Color(hex: "#E0F2FE"), color: Color(hex: "#0369A1")) }
}

struct Tile: View {
    enum Tone { case blue, orange, green, red }
    var icon: String
    var tone: Tone = .blue

    var body: some View {
        let (fill, color): (String, String) = switch tone {
        case .blue: ("#E0F2FE", "#0369A1")
        case .orange: ("#FFEDD5", "#C2410C")
        case .green: ("#DCFCE7", "#15803D")
        case .red: ("#FEE2E2", "#DC2626")
        }
        Image(systemName: icon)
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(Color(hex: color))
            .frame(width: 36, height: 36)
            .background(Color(hex: fill), in: RoundedRectangle(cornerRadius: 10))
            .accessibilityHidden(true)
    }
}

struct AvatarView: View {
    var text: String
    var color: Color
    var size: CGFloat = 34

    var body: some View {
        Text(text)
            .font(.system(size: size * 0.4, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(color, in: Circle())
            .accessibilityHidden(true)
    }
}

struct ErrorText: View {
    var text: String?
    var body: some View {
        if let text { Text(text).font(.system(size: 13)).foregroundStyle(Theme.minus) }
    }
}

struct FormField: View {
    var label: String
    @Binding var text: String
    var error: String?
    var placeholder = ""
    var secure = false
    var keyboard: UIKeyboardType = .default
    var content: UITextContentType?
    @State private var revealed = false
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label).font(.system(size: 14, weight: .semibold))
            HStack {
                Group {
                    if secure && !revealed { SecureField(placeholder, text: $text) } else { TextField(placeholder, text: $text) }
                }
                .focused($focused)
                .keyboardType(keyboard)
                .textContentType(revealed ? nil : content) // กดดูรหัสแล้วแปลว่าอยากพิมพ์เอง ไม่ต้องให้ระบบแนะนำ
                .textInputAutocapitalization(secure || keyboard == .emailAddress ? .never : .sentences)
                .autocorrectionDisabled(secure || keyboard != .default)
                .accessibilityLabel(label)
                if secure {
                    Button { revealed.toggle() } label: { Image(systemName: revealed ? "eye.slash" : "eye").foregroundStyle(Theme.body).frame(width: 32, height: 40) }
                        .accessibilityLabel(revealed ? "ซ่อนรหัสผ่าน" : "แสดงรหัสผ่าน")
                }
            }
            .font(.system(size: 16))
            .padding(.horizontal, 13)
            .frame(height: 46)
            .background(.white, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(error != nil ? Theme.minus : focused ? Theme.link : Color(hex: "#CBD5E1"), lineWidth: focused ? 2 : 1))
            ErrorText(text: error)
        }
    }
}

/// หน้าต่างที่เลื่อนขึ้นจากด้านล่าง สูงเท่าเนื้อหา
struct SheetScaffold<Content: View>: View {
    var title: String
    @ViewBuilder var content: Content
    @Environment(\.dismiss) private var dismiss
    @State private var height: CGFloat = 360

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(title).font(.system(size: 18, weight: .bold)).accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button { dismiss() } label: { Image(systemName: "xmark").font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.body).frame(width: 44, height: 44) }
                        .accessibilityLabel("ปิด")
                }
                content
            }
            .padding(.horizontal, 20).padding(.top, 14).padding(.bottom, 20)
            .background {
                GeometryReader { g in
                    Color.clear.onAppear { height = g.size.height }.onChange(of: g.size.height) { _, new in height = new }
                }
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .foregroundStyle(Theme.ink)
        .presentationDetents([.height(height)])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(24)
        .presentationBackground(.white)
    }
}

struct EmptyCard<Actions: View>: View {
    var icon: String
    var title: String
    var text: String
    @ViewBuilder var actions: Actions

    var body: some View {
        VStack(spacing: 10) {
            Tile(icon: icon)
            Text(title).heading()
            Text(text).small().multilineTextAlignment(.center)
            actions
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .card()
    }
}

extension EmptyCard where Actions == EmptyView {
    init(icon: String, title: String, text: String) { self.init(icon: icon, title: title, text: text) { EmptyView() } }
}

struct NoTrip: View {
    var body: some View { EmptyCard(icon: "safari", title: "ยังไม่มีทริป", text: "กดปุ่ม + ด้านบนเพื่อสร้างทริปแรก หรือไปที่แท็บทริปเพื่อใส่รหัสเชิญ") }
}

/// แถบบนของหน้าย่อยและหน้าเข้าสู่ระบบ
struct BackHeader: View {
    var title: String
    var rounded = false
    var back: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Button(action: back) {
                Image(systemName: "chevron.left").font(.system(size: 16, weight: .bold)).frame(width: 40, height: 40)
                    .background(.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(.white.opacity(0.7), lineWidth: 1))
            }
            .accessibilityLabel("กลับ")
            Text(title).font(.system(size: 19, weight: .bold)).accessibilityAddTraits(.isHeader)
            Spacer()
        }
        .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, rounded ? 24 : 14)
        .headerBackground(radius: rounded ? 32 : 0)
    }
}

/// การ์ดที่เป็นรายการแถว มีเส้นคั่น
struct ListCard<Content: View>: View {
    var title: String?
    var trailing: String?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let title {
                HStack {
                    Text(title).accessibilityAddTraits(.isHeader)
                    Spacer()
                    if let trailing { Text(trailing) }
                }
                .font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.body)
                .padding(.horizontal, 14).padding(.vertical, 9)
                Divider()
            }
            content
        }
        .card(padding: 0)
    }
}

struct Row<Trailing: View>: View {
    var title: String
    var icon: String?
    var tone: Tile.Tone = .blue
    var color: Color = Theme.ink
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 10) {
            if let icon { Tile(icon: icon, tone: tone) }
            Text(title).font(.system(size: 14, weight: .bold)).foregroundStyle(color).multilineTextAlignment(.leading)
            Spacer(minLength: 6)
            trailing
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
    }
}

struct Chevron: View {
    var body: some View { Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.body).accessibilityHidden(true) }
}

/// ปุ่มที่รอเซิร์ฟเวอร์ตอบ กันกดซ้ำและแสดงข้อผิดพลาดให้
struct AsyncButton<Label: View>: View {
    var kind: MainButtonStyle.Kind
    var action: () async throws -> Void
    @ViewBuilder var label: Label
    @State private var busy = false
    @State private var problem: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button {
                busy = true
                problem = nil
                Task {
                    do { try await action() } catch is CancellationError {} catch { problem = error.localizedDescription }
                    busy = false
                }
            } label: {
                if busy { ProgressView().tint(kind == .soft || kind == .tint ? Theme.ink : .white) } else { label }
            }
            .buttonStyle(.main(kind))
            .disabled(busy)
            ErrorText(text: problem)
        }
    }
}

extension AsyncButton where Label == Text {
    init(_ title: String, kind: MainButtonStyle.Kind = .orange, action: @escaping () async throws -> Void) {
        self.init(kind: kind, action: action) { Text(title) }
    }
}
