import SwiftUI
import WebKit

private enum MC {
    /// Панель: суцільна темна #1C1C1E, сторінка починається під нею.
    static let band = Color(red: 28 / 255, green: 28 / 255, blue: 30 / 255)
    static let barInk = Color(white: 0.75)
    static let barGrey = Color(white: 0.5)
    static let bar = Color(red: 248 / 255, green: 248 / 255, blue: 250 / 255)
    static let field = Color(red: 221 / 255, green: 221 / 255, blue: 224 / 255)
    static let ink = Color(red: 29 / 255, green: 29 / 255, blue: 31 / 255)
    static let grey = Color(red: 110 / 255, green: 110 / 255, blue: 118 / 255)
    static let side = Color(red: 240 / 255, green: 240 / 255, blue: 243 / 255).opacity(0.96)
    static let capsule = Color.white.opacity(0.78)
    static let urlField = Color(red: 232 / 255, green: 232 / 255, blue: 236 / 255)
    static let line = Color(red: 205 / 255, green: 205 / 255, blue: 208 / 255)
}

// MARK: hit-тести курсора
struct HitModifier: ViewModifier {
    @EnvironmentObject var model: AppModel
    var id: String; var z: Int; var action: () -> Void
    func body(content: Content) -> some View {
        content.background(GeometryReader { g in
            let f = g.frame(in: .named("monitor"))
            Color.clear
                .onAppear { model.monitor.register(id, frame: f, z: z, action: action) }
                .onChange(of: f) { _, nf in model.monitor.register(id, frame: nf, z: z, action: action) }
                .onDisappear { model.monitor.unregister(id) }
        })
    }
}
/// Вертикальне центрування тексту за висотою великої літери «H» (а не за рамкою рядка), щоб текст стояв на одній лінії зі значками.
enum TextInk {
    private static var cache: [String: CGFloat] = [:]
    static func offsetY(size: CGFloat, weight: Font.Weight) -> CGFloat {
        let key = "\(size)|\(weight)"
        if let c = cache[key] { return c }
        let w: UIFont.Weight = weight == .semibold ? .semibold : (weight == .medium ? .medium : (weight == .bold ? .bold : .regular))
        let font = UIFont.systemFont(ofSize: size, weight: w)
        let sc: CGFloat = 4, h = ceil(font.lineHeight), wd = ceil(size * 1.2)
        let fmt = UIGraphicsImageRendererFormat(); fmt.scale = sc; fmt.opaque = false
        let img = UIGraphicsImageRenderer(size: CGSize(width: wd, height: h), format: fmt).image { _ in
            ("H" as NSString).draw(at: .zero, withAttributes: [.font: font, .foregroundColor: UIColor.black])
        }
        var res: CGFloat = 0
        if let cg = img.cgImage, let data = cg.dataProvider?.data, let p = CFDataGetBytePtr(data) {
            let W = cg.width, H = cg.height, bpr = cg.bytesPerRow
            var y0 = H, y1 = -1
            for y in 0..<H { for x in 0..<W where p[y * bpr + x * 4 + 3] > 40 { y0 = min(y0, y); y1 = max(y1, y) } }
            if y1 >= 0 { res = h / 2 - (CGFloat(y0 + y1 + 1) / 2) / sc }
        }
        cache[key] = res
        return res
    }
}
extension View {
    func inkCentered(size: CGFloat, weight: Font.Weight = .regular) -> some View { offset(y: TextInk.offsetY(size: size, weight: weight)) }
}

/// Тема браузера на моніторі: «Системна» іде за темою системи, «Світла» і «Темна» — примусово.
enum MonitorTheme {
    static func isLight(_ raw: String, _ phoneLight: Bool) -> Bool { raw == "light" || (raw != "dark" && phoneLight) }
}

/// Системна тема телефона (застосунок сам завжди темний, тому беремо стиль екрана iPhone, а не середовище SwiftUI).
final class PhoneStyle: ObservableObject {
    static let shared = PhoneStyle()
    @Published private(set) var light = false
    private init() {
        refresh()
        NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in self?.refresh() }
    }
    private func refresh() {
        let l = UIScreen.main.traitCollection.userInterfaceStyle == .light
        if l != light { light = l }
    }
}

/// Кольори панелі браузера на моніторі: темна (як було) і світла (панель #D3D3D7, білі капсули; вибір автора).
struct BarPalette {
    let band: Color, ink: Color, grey: Color, divider: Color, hi: Color, tabOn: Color, tabOff: Color, edge: Color
    static let dark = BarPalette(band: MC.band, ink: MC.barInk, grey: MC.barGrey, divider: Color.white.opacity(0.28), hi: Color.white.opacity(0.14),
                                 tabOn: Color.white.opacity(0.2), tabOff: Color.white.opacity(0.08), edge: .clear)
    static let light = BarPalette(band: Color(red: 211 / 255, green: 211 / 255, blue: 215 / 255), ink: Color(white: 58 / 255), grey: Color(red: 142 / 255, green: 142 / 255, blue: 147 / 255),
                                  divider: Color(white: 0, opacity: 0.12), hi: Color.black.opacity(0.08), tabOn: .white, tabOff: Color.black.opacity(0.06),
                                  edge: Color(red: 185 / 255, green: 185 / 255, blue: 189 / 255))
}

extension View {
    @ViewBuilder fileprivate func barCapsule(light: Bool, edge: Color) -> some View {
        if light { lightCapsule(in: Capsule(), edge: edge) } else { darkCapsule(in: Capsule()) }
    }
    /// Темна тема: плоска капсула (45,45,46) з рамкою 1 px (60,60,61), без Liquid Glass.
    fileprivate func darkCapsule<S: InsettableShape>(in shape: S) -> some View {
        background(shape.fill(Color(red: 45 / 255, green: 45 / 255, blue: 46 / 255))).overlay(shape.strokeBorder(Color(red: 60 / 255, green: 60 / 255, blue: 61 / 255), lineWidth: 1))
    }
    /// Світла тема: біла капсула з рамкою 1 px (без Liquid Glass і без матеріалу).
    fileprivate func lightCapsule<S: InsettableShape>(in shape: S, edge: Color) -> some View {
        background(shape.fill(Color.white)).overlay(shape.strokeBorder(edge, lineWidth: 1))
    }
}

extension View {
    func hit(_ id: String, z: Int = 0, action: @escaping () -> Void = {}) -> some View { modifier(HitModifier(id: id, z: z, action: action)) }
}

struct MonitorRoot: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var settings: SettingsStore
    var body: some View {
        GeometryReader { geo in
            let l = settings.resolution.size
            let k = min(geo.size.width / l.width, geo.size.height / l.height)
            ZStack(alignment: .topLeading) {
                Color.black
                MonitorView()
                    .frame(width: l.width, height: l.height)
                    .scaleEffect(k, anchor: .topLeading)
                    .frame(width: l.width * k, height: l.height * k, alignment: .topLeading)
                    .clipped()
                    .offset(x: (geo.size.width - l.width * k) / 2, y: (geo.size.height - l.height * k) / 2)
            }
        }.ignoresSafeArea()
    }
}

struct MonitorView: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var browser: BrowserStore
    @EnvironmentObject var favorites: FavoritesStore
    @EnvironmentObject var cursor: CursorModel

    var body: some View {
        let tab = browser.current
        ZStack(alignment: .topLeading) {
            Color.white
            let showBars = !(browser.fullscreen && BrowserTab.hidePanelsInFullscreen)
            let barsH: CGFloat = showBars ? (browser.tabs.count > 1 ? 106 : 60) : 0
            ZStack(alignment: .topLeading) {
                ZStack {
                    if tab.isStart { StartPage() } else { WebHost(tab: tab).id(tab.id) }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .hit("content")
                .padding(.top, barsH)
                .clipped()
                if browser.leftSidebar, showBars { LeftSidebar().padding(.leading, 10).padding(.top, barsH + 8).padding(.bottom, 10) }
                if showBars {
                    VStack(spacing: 0) {
                        MonitorToolbar(tab: tab, line: browser.tabs.count <= 1)
                        if browser.tabs.count > 1 { MonitorTabStrip() }
                    }
                }
            }
            if model.route == .tabs { TabOverview() }
            CursorView()
        }
        .coordinateSpace(name: "monitor")
        .font(.system(size: 15))
        .environment(\.colorScheme, .light)
    }
}

struct WebHost: UIViewRepresentable {
    let tab: BrowserTab
    func makeUIView(context: Context) -> WKWebView { tab.webView }
    func updateUIView(_ v: WKWebView, context: Context) {}
}

struct MonitorToolbar: View {
    @AppStorage("monitorTheme") private var theme = "system"
    @ObservedObject private var phone = PhoneStyle.shared
    private var light: Bool { MonitorTheme.isLight(theme, phone.light) }
    private var P: BarPalette { light ? .light : .dark }
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var browser: BrowserStore
    @ObservedObject var tab: BrowserTab
    var line: Bool = true

    var body: some View {
        let focus = model.route == .search
        let fw: CGFloat = focus ? 860 : 760
        ZStack {
            P.band
            HStack(spacing: 10) {
                capsule { icon("sidebar.left", id: "sidebar", on: browser.leftSidebar) { browser.leftSidebar.toggle() } }
                capsule {
                    icon("chevron.left", id: "back", dim: !tab.canGoBack && tab.url == nil, bold: true) { tab.goBack() }
                    Rectangle().fill(P.divider).frame(width: 1, height: 20).frame(height: 44, alignment: .center)
                    icon("chevron.right", id: "fwd", dim: !tab.canGoForward, bold: true) { tab.goForward() }
                }
                Spacer()
            }.padding(.horizontal, 14)
            HStack(spacing: 8) {
                if focus {
                    if model.searchText.isEmpty { Text("Пошук або адреса").foregroundStyle(P.grey) }
                    else { Text(model.searchText).font(.system(size: 15, weight: .medium)).foregroundStyle(P.ink).lineLimit(1).truncationMode(.head).padding(.horizontal, 20) }
                }
                else {
                    if tab.url != nil { SFGlyph("lock.fill", size: 11, color: P.grey) }
                    Text(tab.host.isEmpty ? "Пошук або адреса" : tab.host).font(.system(size: 15, weight: .medium)).foregroundStyle(tab.host.isEmpty ? P.grey : P.ink).inkCentered(size: 15, weight: .medium)
                }
            }
            .frame(width: fw, height: 44)
            .barCapsule(light: light, edge: P.edge)
            .overlay(Capsule().stroke(Theme.blue, lineWidth: focus ? 2 : 0))
            .overlay(alignment: .bottomLeading) {
                if tab.isLoading && !focus {
                    Capsule().fill(Theme.blue).frame(width: max(0, (fw - 36) * CGFloat(max(tab.progress, 0.05))), height: 3)
                        .padding(.leading, 18).padding(.bottom, 3)
                }
            }
            .overlay(alignment: .trailing) {
                if !focus { SFGlyph(tab.isLoading ? "xmark" : "arrow.clockwise", size: 17, color: P.grey, weight: .medium).padding(.trailing, 14) }
            }
            .hit("url", z: 1) { model.route = .search }
            HStack(spacing: 10) {
                Spacer()
                capsule {
                    icon("square.and.arrow.up", id: "share") {
                        if let u = tab.url { UIPasteboard.general.string = u.absoluteString }
                    }
                    icon("plus", id: "newtab") { browser.newTab() }
                    icon("square.on.square", id: "tabsbtn") { browser.current.snapshot(size: .zero); model.route = .tabs }
                }
            }.padding(.horizontal, 14)
        }
        .frame(height: 60)
        .environment(\.colorScheme, light ? .light : .dark)
    }

    private func capsule<C: View>(@ViewBuilder _ c: () -> C) -> some View {
        HStack(spacing: 0) { c() }
            .padding(.horizontal, 4).frame(height: 44)
            .barCapsule(light: light, edge: P.edge)
    }

    private func icon(_ n: String, id: String, on: Bool = false, dim: Bool = false, bold: Bool = false, action: @escaping () -> Void) -> some View {
        SFGlyph(n, size: 17, color: P.ink.opacity(dim ? 0.3 : 0.85), weight: bold ? .semibold : .regular)
            .frame(width: 36, height: 36)
            .background(on ? P.hi : .clear, in: Circle())
            .hit(id, z: 1, action: action)
    }
}

struct MonitorTabStrip: View {
    @AppStorage("monitorTheme") private var theme = "system"
    @ObservedObject private var phone = PhoneStyle.shared
    private var light: Bool { MonitorTheme.isLight(theme, phone.light) }
    @EnvironmentObject var browser: BrowserStore
    var body: some View {
        HStack(spacing: 8) {
            ForEach(browser.tabs) { t in
                TabStripItem(tab: t, active: t.id == browser.selectedID)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14).frame(height: 46)
        .background(light ? BarPalette.light.band : MC.band)
        .environment(\.colorScheme, light ? .light : .dark)
    }
}

struct TabStripItem: View {
    @AppStorage("monitorTheme") private var theme = "system"
    @ObservedObject private var phone = PhoneStyle.shared
    private var light: Bool { MonitorTheme.isLight(theme, phone.light) }
    private var P: BarPalette { light ? .light : .dark }
    @EnvironmentObject var browser: BrowserStore
    @ObservedObject var tab: BrowserTab
    var active: Bool
    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            if active {
                SFGlyph("xmark", size: 10, color: P.grey, weight: .bold)
                    .frame(width: 22, height: 22)
                    .hit("closeTab-\(tab.id)", z: 2) { browser.close(tab.id) }
            }
            SiteTile(host: tab.host.isEmpty ? tab.displayTitle : tab.host, size: 17)
            Text(tab.displayTitle).font(.system(size: 13, weight: .medium)).foregroundStyle(active ? P.ink : P.grey).lineLimit(1).inkCentered(size: 13, weight: .medium)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12).frame(width: 240, height: 34)
        .background(active ? P.tabOn : P.tabOff, in: Capsule())
        .shadow(color: .black.opacity(active ? 0.14 : 0), radius: 2, y: 1)
        .hit("tab-\(tab.id)", z: 1) { browser.select(tab.id) }
    }
}

struct LeftSidebar: View {
    @EnvironmentObject var browser: BrowserStore
    @EnvironmentObject var favorites: FavoritesStore
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header("Закладки")
            ForEach(favorites.items) { f in
                row(host: f.name, title: f.name, selected: false)
                    .hit("bm-\(f.id)", z: 1) { if let u = URL(string: f.url) { browser.current.load(u) } }
            }
            header("Відкриті вкладки")
            ForEach(browser.tabs) { t in
                row(host: t.host.isEmpty ? t.displayTitle : t.host, title: t.displayTitle, selected: t.id == browser.selectedID)
                    .hit("sbtab-\(t.id)", z: 1) { browser.select(t.id) }
            }
            Spacer()
        }
        .padding(14)
        .frame(width: 290).frame(maxHeight: .infinity, alignment: .top)
        .lightCapsule(in: RoundedRectangle(cornerRadius: 26), edge: BarPalette.light.edge)
        .shadow(color: .black.opacity(0.16), radius: 14, y: 5)
    }
    private func header(_ t: String) -> some View {
        Text(t).font(.system(size: 13, weight: .semibold)).foregroundStyle(MC.grey).padding(.horizontal, 10).padding(.top, 12).padding(.bottom, 6)
    }
    private func row(host: String, title: String, selected: Bool) -> some View {
        HStack(spacing: 12) {
            SiteTile(host: host, size: 24)
            Text(title).font(.system(size: 15, weight: .medium)).foregroundStyle(selected ? Theme.blue : MC.ink).lineLimit(1)
        }
        .padding(.horizontal, 10).frame(maxWidth: .infinity, alignment: .leading).frame(height: 38)
        .background(selected ? Color.white.opacity(0.55) : .clear, in: RoundedRectangle(cornerRadius: 12))
    }
}

struct StartPage: View {
    @EnvironmentObject var favorites: FavoritesStore
    @EnvironmentObject var browser: BrowserStore
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 40 / 255, green: 70 / 255, blue: 150 / 255), Color(red: 100 / 255, green: 120 / 255, blue: 120 / 255)], startPoint: .top, endPoint: .bottom)
            VStack(spacing: 36) {
                Text("Вибране").font(.system(size: 32, weight: .bold)).foregroundStyle(.white)
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(100), spacing: 20), count: 4), spacing: 28) {
                    ForEach(favorites.items) { f in
                        VStack(spacing: 14) {
                            Text(f.letter).font(.system(size: 34, weight: .bold)).foregroundStyle(.white)
                                .frame(width: 80, height: 80).background(f.swiftColor, in: RoundedRectangle(cornerRadius: 20))
                            Text(f.name).font(.system(size: 15, weight: .medium)).foregroundStyle(.white).lineLimit(1)
                        }
                        .hit("fav-\(f.id)", z: 1) { if let u = URL(string: f.url) { browser.current.load(u) } }
                    }
                }
            }
        }
    }
}

struct TabOverview: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var browser: BrowserStore
    var body: some View {
        ZStack(alignment: .top) {
            Color(red: 196 / 255, green: 198 / 255, blue: 206 / 255)
            VStack(spacing: 0) {
                MC.bar.frame(height: 52).overlay(Text("Огляд вкладок").font(.system(size: 15, weight: .medium)).foregroundStyle(MC.ink))
                    .overlay(alignment: .bottom) { Rectangle().fill(MC.line).frame(height: 1) }
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(540), spacing: 60), count: 3), spacing: 80) {
                    ForEach(browser.tabs) { t in OverviewCard(tab: t) }
                }.padding(.top, 88)
                Spacer()
            }
            VStack { Spacer()
                Text("+ Нова вкладка").font(.system(size: 15, weight: .medium)).foregroundStyle(MC.ink)
                    .frame(width: 220, height: 36).background(.white, in: Capsule())
                    .hit("ov-new", z: 5) { browser.newTab(); model.route = .control }
                    .padding(.bottom, 24)
            }
        }
    }
}

struct OverviewCard: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var browser: BrowserStore
    @ObservedObject var tab: BrowserTab
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(tab.displayTitle).font(.system(size: 18, weight: .bold)).foregroundStyle(MC.ink).lineLimit(1)
                Spacer()
                Image(systemName: "xmark").font(.system(size: 14, weight: .bold)).foregroundStyle(MC.grey).frame(width: 30, height: 30)
                    .hit("ovclose-\(tab.id)", z: 6) { browser.close(tab.id) }
            }
            Group { if let i = tab.thumbnail { Image(uiImage: i).resizable().scaledToFill() } else { MC.field } }
                .frame(width: 500, height: 230).clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .padding(20).frame(width: 540, height: 360, alignment: .top)
        .background(.white, in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Theme.blue, lineWidth: tab.id == browser.selectedID ? 3 : 0))
        .hit("ovtab-\(tab.id)", z: 5) { browser.select(tab.id); model.route = .control }
    }
}

struct CursorView: View {
    @EnvironmentObject var cursor: CursorModel
    @EnvironmentObject var settings: SettingsStore
    var body: some View {
        let k = CGFloat(settings.cursorScale) * 1.4
        Path { p in
            p.move(to: .zero); p.addLine(to: CGPoint(x: 0, y: 17)); p.addLine(to: CGPoint(x: 4.5, y: 13))
            p.addLine(to: CGPoint(x: 8, y: 20)); p.addLine(to: CGPoint(x: 10.5, y: 19)); p.addLine(to: CGPoint(x: 7, y: 12)); p.addLine(to: CGPoint(x: 13, y: 12)); p.closeSubpath()
        }
        .fill(Color.black)
        .overlay(Path { p in
            p.move(to: .zero); p.addLine(to: CGPoint(x: 0, y: 17)); p.addLine(to: CGPoint(x: 4.5, y: 13))
            p.addLine(to: CGPoint(x: 8, y: 20)); p.addLine(to: CGPoint(x: 10.5, y: 19)); p.addLine(to: CGPoint(x: 7, y: 12)); p.addLine(to: CGPoint(x: 13, y: 12)); p.closeSubpath()
        }.stroke(Color.white, lineWidth: 1.2))
        .frame(width: 13, height: 20, alignment: .topLeading)
        .scaleEffect(k, anchor: .topLeading)
        .offset(x: cursor.pos.x, y: cursor.pos.y)
        .opacity(cursor.visible ? 1 : 0)
        .animation(.easeOut(duration: 0.1), value: cursor.visible)
        .allowsHitTesting(false)
    }
}


/// Значок сайту: літера на кольоровій плитці (колір стабільний за назвою хоста).
struct SiteTile: View {
    let host: String
    var size: CGFloat = 20
    var body: some View {
        let colors: [Color] = [.red, .orange, .blue, .green, .purple, .pink, .teal, .indigo]
        let sum = host.unicodeScalars.reduce(0) { $0 &+ Int($1.value) }
        Text(String(host.first.map { String($0) }?.uppercased() ?? "•"))
            .font(.system(size: size * 0.55, weight: .bold)).foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(colors[sum % colors.count], in: RoundedRectangle(cornerRadius: size * 0.28))
    }
}
