import SwiftUI

enum Theme {
    static let card = Color(white: 28 / 255)
    static let raised = Color(white: 42 / 255)
    static let dim = Color(white: 156 / 255)
    static let faint = Color(white: 129 / 255)
    static let hair = Color(uiColor: .separator)
    static let blue = Color(uiColor: .systemBlue)
    static let green = Color(uiColor: .systemGreen)
    static let red = Color(uiColor: .systemRed)
    static let trackText = Color(white: 205 / 255)
    static let trackDim = Color(white: 135 / 255)
    static let margin: CGFloat = 16
    static let gap: CGFloat = 8
}

// MARK: Liquid Glass (iOS 26+) з запасним матеріалом для старіших систем
struct GlassModifier<S: Shape>: ViewModifier {
    let shape: S
    /// Налаштування «Вигляд → Liquid Glass»: вимкнено — плоский матеріал із рамкою, як на iOS 17–25.
    @AppStorage("liquidGlass") private var on = true
    @ViewBuilder
    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *), on {
            content.glassEffect(.regular.interactive(), in: shape)
        } else {
            content.background(.ultraThinMaterial, in: shape).overlay(shape.stroke(Color.white.opacity(0.18), lineWidth: 0.8))
        }
        #else
        content.background(.ultraThinMaterial, in: shape).overlay(shape.stroke(Color.white.opacity(0.18), lineWidth: 0.8))
        #endif
    }
}

extension View {
    func glass<S: Shape>(in shape: S) -> some View { modifier(GlassModifier(shape: shape)) }
}

struct GlassCircleButton<Content: View>: View {
    var size: CGFloat = 48
    var action: () -> Void
    @ViewBuilder var content: () -> Content
    var body: some View {
        Button(action: action) { content().frame(width: size, height: size).contentShape(Circle()) }
            .buttonStyle(.plain)
            .glass(in: Circle())
    }
}

/// Суцільна «виразна» капсула (як «Готово»): колір + світлий обідок.
struct ProminentCapsule<Content: View>: View {
    var color: Color = Theme.blue
    var height: CGFloat = 48
    var action: () -> Void = {}
    @ViewBuilder var content: () -> Content
    var body: some View {
        Button(action: action) {
            content().frame(height: height).padding(.horizontal, 18)
                .background(color, in: Capsule())
                .overlay(Capsule().stroke(Color.white.opacity(0.35), lineWidth: 0.8))
        }.buttonStyle(.plain)
    }
}

/// Іконка вкладок (однакова на iPhone і на моніторі).
struct TabsGlyph: View {
    var color: Color = .white
    var u: CGFloat = 1
    var body: some View { MXIcon(kind: .tabs, color: color, u: u).frame(width: 26 * u, height: 26 * u) }
}

/// Іконка меню сторінки в адресному рядку.
struct PageMenuGlyph: View {
    var color: Color = .white
    var body: some View { MXIcon(kind: .pageMenu, color: color) }
}

extension Color {
    static func gray(_ v: Double) -> Color { Color(white: v / 255) }
}
