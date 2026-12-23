import SwiftUI

/// Colors from docs/styles.css, so the app and the site look like one product:
/// one bright daytime playground look.
enum Theme {
    static let accent = Color(hex: 0x7C3AED)
    static let onAccent = Color.white
    static let accentSoft = Color(hex: 0xEDE9FE)
    static let ink = Color(hex: 0x2B1D4F)
    static let muted = Color(hex: 0x5D5480)
    static let card = Color.white
    static let line = Color(hex: 0xFFD86B)
    static let caution = Color(hex: 0xC2281F)
    static let cautionSoft = Color(hex: 0xFEE2E2)
    static let today = Color(hex: 0x0E7C7B)
    static let go = Color(hex: 0x15803D)

    static let background = LinearGradient(
        colors: [Color(hex: 0x9FDCFF), Color(hex: 0xD9F2FF), Color(hex: 0xFFF6D8)],
        startPoint: .top, endPoint: .bottom)

    /// One per adventure, in the order the themes are listed.
    static let adventures: [(emoji: String, color: Color)] = [
        ("🐒", Color(hex: 0xDCFCE7)), ("🦸", Color(hex: 0xFEE2E2)), ("🚀", Color(hex: 0xE0E7FF)),
        ("🦁", Color(hex: 0xFFEDD5)), ("🐙", Color(hex: 0xCFFAFE)), ("🎈", Color(hex: 0xFEF9C3)),
    ]
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

struct CardStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Theme.card)
                    .shadow(color: Theme.ink.opacity(0.12), radius: 0, y: 8)
            }
            .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(Theme.line, lineWidth: 2))
    }
}

extension View {
    func card() -> some View { modifier(CardStyle()) }
}

/// Squishes down onto its own shadow when pressed.
struct Squish: ViewModifier {
    let pressed: Bool
    let fill: Color
    @Environment(\.accessibilityReduceMotion) private var still

    func body(content: Content) -> some View {
        content
            .background { Capsule().fill(fill).shadow(color: Theme.ink.opacity(0.28), radius: 0, y: pressed ? 1 : 6) }
            .offset(y: pressed ? 5 : 0)
            .animation(still ? nil : .spring(response: 0.2, dampingFraction: 0.5), value: pressed)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    var tint: Color = Theme.accent
    var tall = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.title2.bold())
            .foregroundStyle(Theme.onAccent)
            .frame(maxWidth: .infinity, minHeight: tall ? 64 : 52)
            .modifier(Squish(pressed: configuration.isPressed, fill: tint))
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    var tint: Color = Theme.ink
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity, minHeight: 48)
            .modifier(Squish(pressed: configuration.isPressed, fill: Theme.line))
    }
}

/// Grows and shrinks forever, unless the phone asks for less motion.
struct Pulse: ViewModifier {
    var scale: CGFloat = 1.08
    var seconds: Double = 0.7
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var big = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(big ? scale : 1)
            .onAppear {
                guard !still else { return }
                withAnimation(.easeInOut(duration: seconds).repeatForever(autoreverses: true)) { big = true }
            }
    }
}

struct Confetti: View {
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var fallen = false
    private static let colors: [Color] = [.orange, .yellow, .green, .cyan, .purple, .pink]

    var body: some View {
        GeometryReader { space in
            ForEach(0..<60, id: \.self) { i in
                RoundedRectangle(cornerRadius: 3)
                    .fill(Self.colors[i % Self.colors.count])
                    .frame(width: 10, height: 16)
                    .rotationEffect(.degrees(fallen ? Double(i * 97 % 720) : 0))
                    .position(x: space.size.width * CGFloat(i * 37 % 100) / 100,
                              y: fallen ? space.size.height + 30 : -30)
                    .animation(.linear(duration: 2.4 + Double(i % 5) * 0.3).delay(Double(i % 12) * 0.1), value: fallen)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { fallen = !still }
        .opacity(still ? 0 : 1)
    }
}

enum Clock {
    /// m:ss, rounding a countdown up so it never shows 0:00 early.
    static func countdown(_ ms: Double) -> String {
        let total = max(0, Int((ms / 1000).rounded(.up)))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
