import SwiftUI

enum Theme {
    /// Пара темна/світла (світла — стандартні кольори iOS, як у BandFace).
    private static func pair(_ dark: UIColor, _ light: UIColor) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dark : light })
    }
    private static func w(_ v: CGFloat, _ a: CGFloat = 1) -> UIColor { UIColor(white: v / 255, alpha: a) }
    static let page = pair(.black, UIColor(red: 242 / 255, green: 242 / 255, blue: 247 / 255, alpha: 1))
    static let card = pair(w(28), .white)
    static let raised = pair(w(42), w(229))
    static let dim = pair(w(156), UIColor(red: 142 / 255, green: 142 / 255, blue: 147 / 255, alpha: 1))
    static let faint = pair(w(129), UIColor(red: 99 / 255, green: 99 / 255, blue: 102 / 255, alpha: 1))
    /// Основний колір значків і написів (білий у темній, чорний у світлій).
    static let ink = pair(.white, .black)
    /// Заливка кнопок «Клік» усередині картки трекпада.
    static let clickFill = pair(.black, UIColor(red: 242 / 255, green: 242 / 255, blue: 247 / 255, alpha: 1))
    static let hintTitle = pair(w(140), UIColor(red: 142 / 255, green: 142 / 255, blue: 147 / 255, alpha: 1))
    static let hintBody = pair(w(105), UIColor(red: 174 / 255, green: 174 / 255, blue: 178 / 255, alpha: 1))
    /// Тонка рамка скла/капсул: світла на темному, сіра на світлому.
    /// Обідок картки трекпада: у темній світліший угорі (як поле вводу в Claude), у світлій сірий.
    static let cardEdge = LinearGradient(colors: [pairEdgeTop, pairEdgeBottom], startPoint: .top, endPoint: .bottom)
    private static let pairEdgeTop = pair(w(74), UIColor(red: 216 / 255, green: 216 / 255, blue: 221 / 255, alpha: 1))
    private static let pairEdgeBottom = pair(w(30), UIColor(red: 216 / 255, green: 216 / 255, blue: 221 / 255, alpha: 1))
    static let glassEdge = pair(UIColor.white.withAlphaComponent(0.18), UIColor(red: 216 / 255, green: 216 / 255, blue: 221 / 255, alpha: 1))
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
            content.background(.ultraThinMaterial, in: shape).overlay(shape.stroke(Theme.glassEdge, lineWidth: 0.8))
        }
        #else
        content.background(.ultraThinMaterial, in: shape).overlay(shape.stroke(Theme.glassEdge, lineWidth: 0.8))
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

/// Оптичне центрування системних значків: символ iOS малюється в рамці з власними полями, тож його фарба
/// не завжди по центру. Один раз малюємо символ у бітмап, знаходимо справжні межі фарби й повертаємо зсув до центру рамки.
enum SFInk {
    private static var cache: [String: CGSize] = [:]
    static func offset(_ name: String, size: CGFloat, weight: Font.Weight) -> CGSize {
        let key = "\(name)|\(size)|\(weight)"
        if let c = cache[key] { return c }
        let w: UIImage.SymbolWeight = weight == .semibold ? .semibold : (weight == .medium ? .medium : (weight == .bold ? .bold : .regular))
        let cfg = UIImage.SymbolConfiguration(pointSize: size, weight: w)
        guard let img = UIImage(systemName: name, withConfiguration: cfg)?.withTintColor(.black, renderingMode: .alwaysOriginal) else { return .zero }
        let pad = ceil(size), sc: CGFloat = 4
        let cw = img.size.width + 2 * pad, ch = img.size.height + 2 * pad
        let fmt = UIGraphicsImageRendererFormat(); fmt.scale = sc; fmt.opaque = false
        let r = UIGraphicsImageRenderer(size: CGSize(width: cw, height: ch), format: fmt).image { _ in img.draw(at: CGPoint(x: pad, y: pad)) }
        var res = CGSize.zero
        if let cg = r.cgImage, let data = cg.dataProvider?.data, let p = CFDataGetBytePtr(data) {
            let W = cg.width, H = cg.height, bpr = cg.bytesPerRow
            var x0 = W, x1 = -1, y0 = H, y1 = -1
            for y in 0..<H { for x in 0..<W where p[y * bpr + x * 4 + 3] > 40 { x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y) } }
            if x1 >= 0 {
                let inkX = (CGFloat(x0 + x1 + 1) / 2) / sc, inkY = (CGFloat(y0 + y1 + 1) / 2) / sc
                res = CGSize(width: cw / 2 - inkX, height: ch / 2 - inkY)
            }
        }
        cache[key] = res
        return res
    }
}

/// Системний значок (SF Symbols), як у браузері на моніторі.
struct SFGlyph: View {
    let name: String
    var size: CGFloat = 20
    var color: Color = Theme.ink
    var weight: Font.Weight = .regular
    init(_ name: String, size: CGFloat = 20, color: Color = Theme.ink, weight: Font.Weight = .regular) {
        self.name = name; self.size = size; self.color = color; self.weight = weight
    }
    var body: some View {
        let o = SFInk.offset(name, size: size, weight: weight)
        return Image(systemName: name).font(.system(size: size, weight: weight)).foregroundStyle(color).offset(x: o.width, y: o.height)
    }
}

/// Іконка вкладок (однакова на iPhone і на моніторі).
struct TabsGlyph: View {
    var color: Color = Theme.ink
    var u: CGFloat = 1
    var body: some View { SFGlyph("square.on.square", size: 22 * u, color: color).frame(width: 26 * u, height: 26 * u) }
}

/// Іконка меню сторінки в адресному рядку.
struct PageMenuGlyph: View {
    var color: Color = Theme.ink
    var body: some View { SFGlyph("ellipsis", size: 20, color: color) }
}

extension Color {
    static func gray(_ v: Double) -> Color { Color(white: v / 255) }
}
