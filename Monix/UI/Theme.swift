import SwiftUI

enum Theme {
    static let card = Color(uiColor: .secondarySystemBackground)       // (28,28,30) у темній темі
    static let raised = Color(uiColor: .tertiarySystemBackground)      // (44,44,46)
    static let dim = Color(uiColor: .secondaryLabel)
    static let faint = Color(uiColor: .tertiaryLabel)
    static let hair = Color(uiColor: .separator)
    static let blue = Color(uiColor: .systemBlue)
    static let green = Color(uiColor: .systemGreen)
    static let red = Color(uiColor: .systemRed)
    static let trackText = Color(white: 0.78)
    static let trackDim = Color(white: 0.53)
    static let margin: CGFloat = 16
    static let gap: CGFloat = 8
}

// MARK: Liquid Glass (iOS 26+) з запасним матеріалом для старіших систем
extension View {
    @ViewBuilder
    func glass<S: Shape>(in shape: S) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular.interactive(), in: shape)
        } else {
            self.background(.ultraThinMaterial, in: shape).overlay(shape.stroke(Color.white.opacity(0.18), lineWidth: 0.8))
        }
        #else
        self.background(.ultraThinMaterial, in: shape).overlay(shape.stroke(Color.white.opacity(0.18), lineWidth: 0.8))
        #endif
    }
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

/// Іконка вкладок: дві картки, передня з проміжком над задньою. Однакова на iPhone і на моніторі.
struct TabsGlyph: View {
    var color: Color = .white
    var u: CGFloat = 1
    var body: some View {
        Canvas { ctx, size in
            let s = 12.5 * u, r = 3.8 * u, gap = 1.5 * u, wd = 1.9 * u
            let o = s + 4.5 * u
            let ox = (size.width - o) / 2, oy = (size.height - o) / 2
            let back = CGRect(x: ox, y: oy, width: s, height: s)
            let front = CGRect(x: ox + o - s, y: oy + o - s, width: s, height: s)
            var c2 = ctx
            let hole = Path(roundedRect: front.insetBy(dx: -(gap + wd / 2), dy: -(gap + wd / 2)), cornerRadius: r + gap + wd / 2)
            c2.clip(to: hole, options: .inverse)
            c2.stroke(Path(roundedRect: back, cornerRadius: r), with: .color(color), lineWidth: wd)
            ctx.stroke(Path(roundedRect: front, cornerRadius: r), with: .color(color), lineWidth: wd)
        }
        .frame(width: 26 * u, height: 26 * u)
    }
}

/// Іконка меню сторінки в адресному рядку.
struct PageMenuGlyph: View {
    var color: Color = .white
    var body: some View {
        Canvas { ctx, _ in
            ctx.fill(Path(roundedRect: CGRect(x: 1, y: 3, width: 7, height: 7), cornerRadius: 2), with: .color(color))
            var l = Path(); l.move(to: CGPoint(x: 10, y: 6.5)); l.addLine(to: CGPoint(x: 19, y: 6.5))
            l.move(to: CGPoint(x: 1, y: 11.5)); l.addLine(to: CGPoint(x: 19, y: 11.5))
            l.move(to: CGPoint(x: 1, y: 16.5)); l.addLine(to: CGPoint(x: 14, y: 16.5))
            ctx.stroke(l, with: .color(color), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
        }.frame(width: 20, height: 20)
    }
}

extension Color {
    static func gray(_ v: Double) -> Color { Color(white: v / 255) }
}
