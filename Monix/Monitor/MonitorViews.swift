import SwiftUI
import WebKit

private enum MC {
    /// Панель: суцільна темна #1C1C1E, сторінка починається під нею.
    static let band = Color(red: 28 / 255, green: 28 / 255, blue: 30 / 255)
    static let barInk = Color(white: 0.75)
    static let barGrey = Color(white: 0.5)
}

// MARK: hit-тести курсора
struct HitModifier: ViewModifier {
    @EnvironmentObject var model: AppModel
    var id: String; var z: Int; var action: () -> Void
    var secondary: (() -> Void)? = nil
    func body(content: Content) -> some View {
        content.background(GeometryReader { g in
            let f = g.frame(in: .named("monitor"))
            Color.clear
                .onAppear { model.monitor.register(id, frame: f, z: z, action: action, secondary: secondary) }
                .onChange(of: f) { _, nf in model.monitor.register(id, frame: nf, z: z, action: action, secondary: secondary) }
                .onDisappear { model.monitor.unregister(id) }
        })
    }
}
/// Тема браузера на моніторі: «Системна» іде за темою системи, «Світла» і «Темна» — примусово.
enum MonitorTheme {
    static func isLight(_ raw: String, _ phoneLight: Bool) -> Bool { raw == "light" || (raw != "dark" && phoneLight) }
    /// Тема для сайтів (`prefers-color-scheme`): «Світла» і «Темна» — примусово, «Системна» — за темою iPhone.
    static func webStyle() -> UIUserInterfaceStyle {
        let raw = UserDefaults.standard.string(forKey: "monitorTheme") ?? "system"
        return isLight(raw, PhoneStyle.shared.light) ? .light : .dark
    }
}

/// Системна тема телефона (застосунок сам завжди темний, тому беремо стиль екрана iPhone, а не середовище SwiftUI).
final class PhoneStyle: ObservableObject {
    static let shared = PhoneStyle()
    @Published private(set) var light = false
    private init() {
        refresh()
        NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in self?.refresh() }
    }
    func update() { refresh() }
    private func refresh() {
        let l = UIScreen.main.traitCollection.userInterfaceStyle == .light
        if l != light { light = l }
    }
}

/// Кольори панелі браузера на моніторі: темна (як було) і світла (панель #D3D3D7, білі капсули; вибір автора).
struct BarPalette {
    let band: Color, ink: Color, grey: Color, divider: Color, hi: Color, tabOn: Color, tabOff: Color, edge: Color
    /// Вкладки і ліва панель: суцільні кольори без прозорості.
    let chip: Color, chipInk: Color, panel: Color, sel: Color, sep: Color, row: Color
    private static func c(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r / 255, green: g / 255, blue: b / 255) }
    static let dark = BarPalette(band: MC.band, ink: MC.barInk, grey: MC.barGrey, divider: Color.white.opacity(0.28), hi: Color.white.opacity(0.14),
                                 tabOn: c(45, 45, 46), tabOff: c(38, 38, 40), edge: c(60, 60, 61),
                                 chip: c(60, 60, 62), chipInk: c(199, 199, 204), panel: c(35, 35, 37), sel: c(58, 58, 61), sep: c(60, 60, 61), row: c(242, 242, 247))
    static let light = BarPalette(band: c(211, 211, 215), ink: Color(white: 58 / 255), grey: c(142, 142, 147),
                                  divider: Color(white: 0, opacity: 0.12), hi: Color.black.opacity(0.08), tabOn: .white, tabOff: c(198, 198, 203),
                                  edge: c(185, 185, 189),
                                  chip: c(232, 232, 237), chipInk: c(72, 72, 74), panel: .white, sel: c(236, 236, 241), sep: c(216, 216, 221), row: c(28, 28, 30))
}

/// Тонкий хрестик закриття (малюється лініями, не символом).
struct CloseMark: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.move(to: CGPoint(x: r.maxX, y: r.minY)); p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        return p
    }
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
    func hit(_ id: String, z: Int = 0, secondary: (() -> Void)? = nil, action: @escaping () -> Void = {}) -> some View { modifier(HitModifier(id: id, z: z, action: action, secondary: secondary)) }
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
            let barsH: CGFloat = showBars ? (60 + (favorites.pinnedItems.isEmpty ? 0 : BookmarksBar.height) + (browser.tabs.count > 1 ? 46 : 0)) : 0
            ZStack(alignment: .topLeading) {
                ZStack {
                    if tab.isStart { StartPage() } else { WebHost(tab: tab).id(tab.id) }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .hit("content")
                .padding(.top, barsH)
                .padding(.leading, browser.leftSidebar && showBars ? LeftSidebar.width : 0)   // панель зсуває сайт
                .clipped()
                if browser.leftSidebar, showBars { LeftSidebar().padding(.top, barsH) }
                if showBars {
                    VStack(spacing: 0) {
                        MonitorToolbar(tab: tab, line: browser.tabs.count <= 1)
                        if !favorites.pinnedItems.isEmpty { BookmarksBar() }
                        if browser.tabs.count > 1 { MonitorTabStrip() }
                    }
                }
            }
            if browser.shareMenu, !tab.isStart, tab.url != nil { ShareMenu(tab: tab) }
            if browser.pageMenu != nil, !tab.isStart { PageMenu(tab: tab) }
            if favorites.menuID != nil { TileMenu() }
            if browser.bmOverflow, !favorites.pinnedItems.isEmpty { BookmarkOverflow() }
            if favorites.draft != nil { FavEditor() }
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
                    Text(tab.host.isEmpty ? "Пошук або адреса" : tab.host).font(.system(size: 15, weight: .medium)).foregroundStyle(tab.host.isEmpty ? P.grey : P.ink)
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
                    icon("square.and.arrow.up", id: "share", on: browser.shareMenu, dy: -1) {
                        if tab.url != nil { browser.shareMenu.toggle() }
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

    private func icon(_ n: String, id: String, on: Bool = false, dim: Bool = false, bold: Bool = false, dy: CGFloat = 0, action: @escaping () -> Void) -> some View {
        SFGlyph(n, size: 17, color: P.ink.opacity(dim ? 0.3 : 0.85), weight: bold ? .semibold : .regular)
            .offset(y: dy).frame(width: 36, height: 36)
            .background(on ? P.hi : .clear, in: Circle())
            .hit(id, z: 1, action: action)
    }
}

struct MonitorTabStrip: View {
    @AppStorage("monitorTheme") private var theme = "system"
    @ObservedObject private var phone = PhoneStyle.shared
    private var light: Bool { MonitorTheme.isLight(theme, phone.light) }
    private var P: BarPalette { light ? .light : .dark }
    @EnvironmentObject var browser: BrowserStore
    /// Ширини вкладок: до 240, а коли їх багато — стискаються порівну, щоб усе вмістилось у рядок (активна не вужча за 96).
    private func widths(_ avail: CGFloat) -> (active: CGFloat, other: CGFloat) {
        let n = CGFloat(max(browser.tabs.count, 1))
        let even = min(240, (avail - 8 * (n - 1)) / n)
        if even >= 96 || n == 1 { return (max(even, 96), max(even, 96)) }
        let active = CGFloat(96)
        let other = max(34, (avail - active - 8 * (n - 1)) / max(n - 1, 1))
        return (active, other)
    }
    var body: some View {
        GeometryReader { g in
            let w = widths(g.size.width - 28 - 34 - 8)
            HStack(spacing: 8) {
                ForEach(browser.tabs) { t in
                    let on = t.id == browser.selectedID
                    TabStripItem(tab: t, active: on, width: on ? w.active : w.other)
                }
                SFGlyph("plus", size: 14, color: P.grey, weight: .medium)
                    .frame(width: 34, height: 34).background(P.tabOff, in: Circle())
                    .hit("newtab-strip", z: 1) { browser.newTab() }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14).frame(width: g.size.width, height: 46)
        }
        .frame(maxWidth: .infinity).frame(height: 46)
        .background(P.band)
        .clipped()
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
    var width: CGFloat = 240
    var body: some View {
        // Усі елементи вкладки на одній лінії по центру; хрестик закриття праворуч (лише в активній)
        HStack(alignment: .center, spacing: 8) {
            SiteTile(host: tab.host.isEmpty ? tab.displayTitle : tab.host, size: 18)
            if width >= 72 {
                Text(tab.displayTitle).font(.system(size: 13, weight: .medium)).foregroundStyle(active ? P.ink : P.grey).lineLimit(1).truncationMode(.tail)
                    .capCentered(size: 13, weight: .medium)
            }
            if width >= 72 { Spacer(minLength: 0) }
            if active {
                CloseMark().stroke(P.chipInk, style: StrokeStyle(lineWidth: 1.6, lineCap: .round)).frame(width: 8, height: 8)
                    .frame(width: 22, height: 22).background(P.chip, in: Circle())
                    .hit("closeTab-\(tab.id)", z: 2) { browser.close(tab.id) }
            }
        }
        .padding(.leading, width >= 72 ? 12 : 0).padding(.trailing, active ? 5 : (width >= 72 ? 12 : 0)).frame(width: width, height: 34)
        .background(active ? P.tabOn : P.tabOff, in: Capsule())
        .overlay(Capsule().strokeBorder(P.edge, lineWidth: active ? 1 : 0))
        .hit("tab-\(tab.id)", z: 1) { browser.select(tab.id) }
    }
}

struct LeftSidebar: View {
    @AppStorage("monitorTheme") private var theme = "system"
    @ObservedObject private var phone = PhoneStyle.shared
    private var light: Bool { MonitorTheme.isLight(theme, phone.light) }
    private var P: BarPalette { light ? .light : .dark }
    @EnvironmentObject var browser: BrowserStore
    @EnvironmentObject var favorites: FavoritesStore
    static let width: CGFloat = 290
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header("Закладки")
            ForEach(favorites.items) { f in
                row(host: f.name, title: f.name, selected: false)
                    .hit("bm-\(f.id)", z: 1) { if let u = URL(string: f.url) { browser.current.load(u) } }
            }
            Rectangle().fill(P.sep).frame(height: 1).padding(.horizontal, 10).padding(.top, 10)
            header("Відкриті вкладки")
            ForEach(browser.tabs) { t in
                row(host: t.host.isEmpty ? t.displayTitle : t.host, title: t.displayTitle, selected: t.id == browser.selectedID)
                    .hit("sbtab-\(t.id)", z: 1) { browser.select(t.id) }
            }
            Spacer()
        }
        .padding(.horizontal, 12).padding(.vertical, 6)
        .frame(width: Self.width).frame(maxHeight: .infinity, alignment: .top)
        .background(P.panel)
        .overlay(alignment: .trailing) { Rectangle().fill(P.edge).frame(width: 1) }
    }
    private func header(_ t: String) -> some View {
        Text(t.uppercased()).font(.system(size: 12, weight: .semibold)).tracking(0.6).foregroundStyle(P.grey).padding(.horizontal, 10).padding(.top, 14).padding(.bottom, 6)
    }
    private func row(host: String, title: String, selected: Bool) -> some View {
        HStack(spacing: 12) {
            SiteTile(host: host, size: 24)
            Text(title).font(.system(size: 15, weight: .medium)).foregroundStyle(P.row).lineLimit(1)
        }
        .padding(.horizontal, 10).frame(maxWidth: .infinity, alignment: .leading).frame(height: 40)
        .background(selected ? P.sel : P.panel, in: RoundedRectangle(cornerRadius: 12)).padding(.vertical, 2)
    }
}

struct StartPage: View {
    @EnvironmentObject var favorites: FavoritesStore
    @EnvironmentObject var browser: BrowserStore
    @EnvironmentObject var model: AppModel
    @AppStorage("monitorTheme") private var theme = "system"
    @ObservedObject private var phone = PhoneStyle.shared
    private var light: Bool { MonitorTheme.isLight(theme, phone.light) }
    /// Фон «Чверті кіл», Графіт: темна — фон #1C1C1E, кола #2E2E32; світла — фон #F2F2F7, кола #DCDCE2.
    private var bg: Color { light ? Color(red: 242 / 255, green: 242 / 255, blue: 247 / 255) : Color(red: 28 / 255, green: 28 / 255, blue: 30 / 255) }
    private var circle: Color { light ? Color(red: 220 / 255, green: 220 / 255, blue: 226 / 255) : Color(red: 46 / 255, green: 46 / 255, blue: 50 / 255) }
    private var text: Color { light ? Color(red: 28 / 255, green: 28 / 255, blue: 30 / 255) : .white }
    var body: some View {
        ZStack {
            VStack(spacing: 36) {
                Text("Вибране").font(.system(size: 32, weight: .bold)).foregroundStyle(text)
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(100), spacing: 20), count: 4), spacing: 28) {
                    ForEach(favorites.items) { f in
                        VStack(spacing: 14) {
                            FavIcon(f: f, size: 80, letterScale: 0.42)
                                .overlay(RoundedRectangle(cornerRadius: 20).stroke(Theme.blue, lineWidth: favorites.menuID == f.id ? 3 : 0))
                            Text(f.name).font(.system(size: 15, weight: .medium)).foregroundStyle(text).lineLimit(1)
                        }
                        .hit("fav-\(f.id)", z: 1, secondary: { favorites.menuPos = model.cursor.pos; favorites.menuID = f.id }) { if let u = URL(string: f.url) { browser.current.load(u) } }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // Кола малюються у фоні як накладки: їхній розмір (1120) не впливає на розмір сторінки.
        .background(
            bg.overlay(alignment: .topLeading) { Circle().fill(circle).frame(width: 1120, height: 1120).offset(x: -560, y: -560) }
                .overlay(alignment: .bottomTrailing) { Circle().fill(circle).frame(width: 1120, height: 1120).offset(x: 560, y: 560) }
                .clipped()
        )
        .clipped()
    }
}

struct TabOverview: View {
    @AppStorage("monitorTheme") private var theme = "system"
    @ObservedObject private var phone = PhoneStyle.shared
    private var light: Bool { MonitorTheme.isLight(theme, phone.light) }
    private var P: BarPalette { light ? .light : .dark }
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var browser: BrowserStore
    var body: some View {
        ZStack(alignment: .top) {
            (light ? Color(red: 242 / 255, green: 242 / 255, blue: 247 / 255) : Color(red: 28 / 255, green: 28 / 255, blue: 30 / 255))
            VStack(spacing: 0) {
                P.band.frame(height: 52)
                    .overlay(Text("Огляд вкладок · \(browser.tabs.count)").font(.system(size: 15, weight: .medium)).foregroundStyle(P.row))
                    .overlay(alignment: .bottom) { Rectangle().fill(P.edge).frame(height: 1) }
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(540), spacing: 60), count: 3), spacing: 36) {
                    ForEach(browser.tabs) { t in OverviewCard(tab: t) }
                }.padding(.top, 44)
                Spacer()
            }
            VStack { Spacer()
                Text("+ Нова вкладка").font(.system(size: 15, weight: .medium)).foregroundStyle(P.row)
                    .frame(width: 220, height: 36).background(P.tabOn, in: Capsule())
                    .overlay(Capsule().strokeBorder(P.edge, lineWidth: 1))
                    .hit("ov-new", z: 5) { browser.newTab(); model.route = .control }
                    .padding(.bottom, 24)
            }
        }
    }
}

struct OverviewCard: View {
    @AppStorage("monitorTheme") private var theme = "system"
    @ObservedObject private var phone = PhoneStyle.shared
    private var light: Bool { MonitorTheme.isLight(theme, phone.light) }
    private var P: BarPalette { light ? .light : .dark }
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var browser: BrowserStore
    @ObservedObject var tab: BrowserTab
    var body: some View {
        let sel = tab.id == browser.selectedID
        VStack(spacing: 0) {
            // мініатюра на всю ширину картки, хрестик у куті на суцільному колі
            Group { if let i = tab.thumbnail { Image(uiImage: i).resizable().scaledToFill() } else { P.chip } }
                .frame(width: 540, height: 280).clipped()
                .overlay(alignment: .topTrailing) {
                    CloseMark().stroke(P.chipInk, style: StrokeStyle(lineWidth: 1.6, lineCap: .round)).frame(width: 10, height: 10)
                        .frame(width: 34, height: 34).background(P.panel, in: Circle())
                        .padding(14)
                        .hit("ovclose-\(tab.id)", z: 6) { browser.close(tab.id) }
                }
            HStack(spacing: 14) {
                SiteTile(host: tab.host.isEmpty ? tab.displayTitle : tab.host, size: 44)
                VStack(alignment: .leading, spacing: 5) {
                    Text(tab.displayTitle).font(.system(size: 20, weight: .bold)).foregroundStyle(P.row).lineLimit(1)
                    if !tab.host.isEmpty { Text(tab.host).font(.system(size: 15)).foregroundStyle(P.grey).lineLimit(1) }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 22).frame(width: 540, height: 108)
        }
        .frame(width: 540, height: 388)
        .background(P.panel, in: RoundedRectangle(cornerRadius: 26))
        .clipShape(RoundedRectangle(cornerRadius: 26))
        .overlay(RoundedRectangle(cornerRadius: 26).strokeBorder(sel ? Theme.blue : P.edge, lineWidth: sel ? 3 : 1))
        .hit("ovtab-\(tab.id)", z: 5) { browser.select(tab.id); model.route = .control }
    }
}

/// Значок сайту: літера на кольоровій плитці (колір стабільний за назвою хоста).
struct SiteTile: View {
    let host: String
    var size: CGFloat = 20
    var body: some View {
        let colors: [Color] = [.red, .orange, .blue, .green, .purple, .pink, .teal, .indigo]
        let sum = host.unicodeScalars.reduce(0) { $0 &+ Int($1.value) }
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28).fill(colors[sum % colors.count])
            GlyphLetter(text: String(host.first.map { String($0) }?.uppercased() ?? "•")).fill(Color.white)
        }
        .frame(width: size, height: size)
    }
}

/// Літера, відцентрована у квадраті за контуром самого символу (а не за рядком тексту, що дає зсув вліво-вгору).
/// Лише для літер у плитках значків; решта елементів центрується за рамками. `scale` — висота шрифту від розміру плитки.
struct GlyphLetter: Shape {
    let text: String
    var scale: CGFloat = 0.6
    func path(in r: CGRect) -> Path {
        let font = UIFont.systemFont(ofSize: min(r.width, r.height) * scale, weight: .bold) as CTFont
        var chars = Array(text.utf16.prefix(1))
        var glyphs = [CGGlyph](repeating: 0, count: chars.count)
        guard !chars.isEmpty, CTFontGetGlyphsForCharacters(font, &chars, &glyphs, chars.count),
              let g = CTFontCreatePathForGlyph(font, glyphs[0], nil) else { return Path() }
        var flip = CGAffineTransform(scaleX: 1, y: -1)
        guard let f = g.copy(using: &flip) else { return Path() }
        let bb = f.boundingBox
        var move = CGAffineTransform(translationX: r.midX - bb.midX, y: r.midY - bb.midY)
        guard let out = f.copy(using: &move) else { return Path() }
        return Path(out)
    }
}

/// Плитка закладки: літера на кольорі або значок сайту (якщо вибрано і він завантажився).
struct FavIcon: View {
    let f: Favorite
    var size: CGFloat
    /// Висота літери від розміру плитки: на великих плитках (головна) менша, на малих (панель, вкладки) більша.
    var letterScale: CGFloat = 0.6
    var body: some View {
        let letter = ZStack {
            f.swiftColor
            GlyphLetter(text: f.letter, scale: letterScale).fill(Color.white)
        }.frame(width: size, height: size)
        Group {
            if f.siteIcon == true, let h = URL(string: f.url)?.host, let u = URL(string: "https://\(h)/favicon.ico") {
                AsyncImage(url: u) { ph in
                    if let img = ph.image { ZStack { f.swiftColor; img.resizable().scaledToFit().padding(size * 0.2) }.frame(width: size, height: size) } else { letter }
                }
            } else { letter }
        }
        .frame(width: size, height: size).clipShape(RoundedRectangle(cornerRadius: size * 0.25))
    }
}

/// Вікно «Змінити закладку» на моніторі. Текст набирається клавіатурою iPhone.
struct FavEditor: View {
    @AppStorage("monitorTheme") private var theme = "system"
    @ObservedObject private var phone = PhoneStyle.shared
    private var light: Bool { MonitorTheme.isLight(theme, phone.light) }
    private var P: BarPalette { light ? .light : .dark }
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var favorites: FavoritesStore
    private var fieldBG: Color { light ? Color(red: 242 / 255, green: 242 / 255, blue: 247 / 255) : Color(red: 28 / 255, green: 28 / 255, blue: 30 / 255) }

    var body: some View {
        if let d = favorites.draft {
            ZStack {
                Color.clear.contentShape(Rectangle()).hit("fav-scrim", z: 8)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Змінити закладку").font(.system(size: 24, weight: .bold)).foregroundStyle(P.row)
                    FavIcon(f: d, size: 96).frame(maxWidth: .infinity).padding(.top, 22).padding(.bottom, 4)
                    label("Назва"); input(d.name, 0, id: "fe-name")
                    label("Адреса"); input(d.url, 1, id: "fe-url")
                    label("Значок")
                    HStack(spacing: 6) {
                        seg("Літера", on: d.siteIcon != true, id: "fe-letter") { favorites.draft?.siteIcon = nil }
                        seg("Значок сайту", on: d.siteIcon == true, id: "fe-site") { favorites.draft?.siteIcon = true }
                    }.padding(3).background(fieldBG, in: RoundedRectangle(cornerRadius: 11))
                    if d.siteIcon != true { label("Літера"); input(d.letter, 2, id: "fe-ltr") }
                    label("Колір")
                    HStack(spacing: 12) {
                        ForEach(Array(FavoritesStore.palette.enumerated()), id: \.offset) { i, c in
                            let on = zip(c, d.color).allSatisfy { abs($0 - $1) < 0.01 }
                            Circle().fill(Color(red: c[0], green: c[1], blue: c[2])).frame(width: 36, height: 36)
                                .overlay(Circle().stroke(Theme.blue, lineWidth: on ? 3 : 0).padding(-4))
                                .hit("fe-c\(i)", z: 9) { favorites.draft?.color = c }
                        }
                    }.padding(.horizontal, 6).padding(.vertical, 6)
                    HStack {
                        Text("Видалити").font(.system(size: 16, weight: .semibold)).foregroundStyle(Color(red: 1, green: 0.27, blue: 0.23))
                            .padding(.vertical, 10).hit("fe-del", z: 9) { favorites.deleteDraft() }
                        Spacer()
                        Text("Скасувати").font(.system(size: 16, weight: .semibold)).foregroundStyle(P.row)
                            .padding(.horizontal, 22).frame(height: 40).background(P.sep, in: Capsule())
                            .hit("fe-cancel", z: 9) { favorites.cancelEdit() }
                        Text("Готово").font(.system(size: 16, weight: .semibold)).foregroundStyle(.white)
                            .padding(.horizontal, 22).frame(height: 40).background(Theme.blue, in: Capsule())
                            .hit("fe-ok", z: 9) { favorites.applyEdit() }
                    }.padding(.top, 22)
                }
                .padding(28).frame(width: 600)
                .background(light ? Color.white : P.tabOn, in: RoundedRectangle(cornerRadius: 22))
                .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(P.edge, lineWidth: 1))
            }
            .onAppear { if !model.keyboardOn { model.keyboardOn = true } }
        }
    }
    private func label(_ t: String) -> some View {
        Text(t).font(.system(size: 14, weight: .medium)).foregroundStyle(P.grey).padding(.top, 14).padding(.bottom, 6)
    }
    private func input(_ v: String, _ n: Int, id: String) -> some View {
        let on = favorites.field == n
        return HStack(spacing: 1) {
            Text(v).font(.system(size: 17, weight: .medium)).foregroundStyle(P.row).lineLimit(1).truncationMode(.head)
            if on { Rectangle().fill(Theme.blue).frame(width: 2, height: 22) }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14).frame(height: 44)
        .background(fieldBG, in: RoundedRectangle(cornerRadius: 11))
        .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(on ? Theme.blue : P.edge, lineWidth: on ? 2 : 1))
        .hit(id, z: 9) { favorites.field = n }
    }
    private func seg(_ t: String, on: Bool, id: String, action: @escaping () -> Void) -> some View {
        Text(t).font(.system(size: 14, weight: .semibold)).foregroundStyle(on ? P.row : P.grey)
            .frame(maxWidth: .infinity).frame(height: 34)
            .background(on ? (light ? Color.white : P.tabOn) : .clear, in: RoundedRectangle(cornerRadius: 9))
            .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(on ? P.edge : .clear, lineWidth: 1))
            .hit(id, z: 9, action: action)
    }
}

// MARK: меню правої кнопки: один вигляд для всіх
enum MenuEntry {
    case item(String, red: Bool = false, enabled: Bool = true, close: Bool = true, action: () -> Void)
    case sep
}

/// Спільне меню на моніторі: ширина 260, рядок 40, радіус 14, суцільний фон, без значків.
/// `pos` — лівий верхній кут; з `trailing` — правий верхній. Клік поза меню (будь-якою кнопкою) закриває його.
struct MonitorMenu: View {
    @AppStorage("monitorTheme") private var theme = "system"
    @ObservedObject private var phone = PhoneStyle.shared
    private var light: Bool { MonitorTheme.isLight(theme, phone.light) }
    private var P: BarPalette { light ? .light : .dark }
    let id: String
    let entries: [MenuEntry]
    let pos: CGPoint
    var trailing = false
    let onClose: () -> Void
    static let width: CGFloat = 260

    var body: some View {
        let h = entries.reduce(CGFloat(12)) { acc, e in if case .sep = e { return acc + 9 } else { return acc + 40 } }
        GeometryReader { g in
            let x = trailing ? g.size.width - 14 - Self.width : min(pos.x, g.size.width - Self.width - 12)
            let y = min(pos.y, max(0, g.size.height - h - 12))
            ZStack(alignment: .topLeading) {
                Color.clear.contentShape(Rectangle()).hit("\(id)-scrim", z: 8, secondary: onClose) { onClose() }
                VStack(spacing: 0) {
                    ForEach(Array(entries.enumerated()), id: \.offset) { i, e in
                        switch e {
                        case .sep: Rectangle().fill(P.sep).frame(height: 1).padding(.horizontal, 8).padding(.vertical, 4)
                        case let .item(t, red, en, close, act):
                            Text(t).font(.system(size: 16, weight: .medium))
                                .foregroundStyle(!en ? P.grey.opacity(0.7) : (red ? Color(red: 1, green: 0.27, blue: 0.23) : P.row))
                                .padding(.leading, 14).frame(maxWidth: .infinity, alignment: .leading).frame(height: 40).contentShape(Rectangle())
                                .hit("\(id)-\(i)", z: 9) { if en { if close { onClose() }; act() } }
                        }
                    }
                }
                .padding(6).frame(width: Self.width)
                .background(light ? Color.white : P.tabOn, in: RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(P.edge, lineWidth: 1))
                .offset(x: x, y: y)
            }
        }
    }
}

/// Меню кнопки «Поділитись».
struct ShareMenu: View {
    @EnvironmentObject var browser: BrowserStore
    @EnvironmentObject var favorites: FavoritesStore
    @ObservedObject var tab: BrowserTab
    var body: some View {
        let url = tab.url?.absoluteString ?? ""
        let fav = favorites.contains(url: url)
        let pinned = favorites.items.contains { $0.url == url && $0.pinned == true }
        MonitorMenu(id: "sm", entries: [
            .item("Копіювати посилання") { UIPasteboard.general.string = url },
            .sep,
            .item(fav ? "Прибрати з вибраного" : "Додати у вибране") {
                if fav { favorites.remove(url: url) } else { favorites.add(name: tab.displayTitle, url: url) }
            },
            .item(pinned ? "Відкріпити від панелі закладок" : "Закріпити на панелі закладок") { favorites.togglePin(url: url, name: tab.displayTitle) },
            .sep,
            .item("Поділитись…") { if let u = tab.url { presentShare(u) } },
        ], pos: CGPoint(x: 1920 - 14, y: 64), trailing: true) { browser.shareMenu = false }
    }
}

func presentShare(_ u: URL) {
    let vc = UIActivityViewController(activityItems: [u], applicationActivities: nil)
    var top = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first?.rootViewController
    while let p = top?.presentedViewController { top = p }
    top?.present(vc, animated: true)
}

/// Меню правої кнопки на плитці закладки.
struct TileMenu: View {
    @EnvironmentObject var browser: BrowserStore
    @EnvironmentObject var favorites: FavoritesStore
    var body: some View {
        if let f = favorites.items.first(where: { $0.id == favorites.menuID }) {
            MonitorMenu(id: "tm", entries: [
                .item("Відкрити") { if let u = URL(string: f.url) { browser.current.load(u) } },
                .item("Відкрити в новій вкладці") { if let u = URL(string: f.url) { browser.newTab().load(u) } },
                .sep,
                .item(f.pinned == true ? "Відкріпити від панелі закладок" : "Закріпити на панелі закладок") { favorites.togglePin(f.id) },
                .item("Змінити…", close: false) { favorites.startEdit(f.id) },
                .item("Видалити", red: true) { favorites.items.removeAll { $0.id == f.id } },
            ], pos: favorites.menuPos) { favorites.menuID = nil }
        }
    }
}

/// Меню правої кнопки на сторінці: набір залежить від того, що під курсором.
struct PageMenu: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var browser: BrowserStore
    @EnvironmentObject var settings: SettingsStore
    @ObservedObject var tab: BrowserTab
    var body: some View {
        if let i = browser.pageMenu {
            MonitorMenu(id: "pm", entries: entries(i), pos: i.pos) { browser.pageMenu = nil }
        }
    }
    private func entries(_ i: PageMenuInfo) -> [MenuEntry] {
        let m = model.monitor
        var e: [MenuEntry] = []
        let hasSel = !i.sel.isEmpty
        if !i.link.isEmpty, let u = URL(string: i.link) {
            e += [.item("Відкрити в новій вкладці") { browser.newTab().load(u) },
                  .item("Копіювати посилання") { UIPasteboard.general.string = i.link },
                  .item("Поділитись…") { presentShare(u) }, .sep]
        }
        if !i.img.isEmpty, let u = URL(string: i.img) {
            e += [.item("Відкрити зображення в новій вкладці") { browser.newTab().load(u) },
                  .item("Копіювати зображення") {
                      URLSession.shared.dataTask(with: u) { d, _, _ in
                          DispatchQueue.main.async {
                              if let d, let im = UIImage(data: d) { UIPasteboard.general.image = im } else { UIPasteboard.general.string = i.img }
                          }
                      }.resume()
                  },
                  .item("Копіювати адресу зображення") { UIPasteboard.general.string = i.img }, .sep]
        }
        if i.edit {
            e += [.item("Вирізати", enabled: hasSel) { m.copySelection(cut: true) },
                  .item("Копіювати", enabled: hasSel) { m.copySelection() },
                  .item("Вставити", enabled: UIPasteboard.general.hasStrings) { m.paste() },
                  .sep, .item("Вибрати все") { m.selectAll() }]
        } else if hasSel {
            let q = String(i.sel.prefix(200))
            e += [.item("Копіювати") { m.copySelection() },
                  .item("Шукати: «\(String(q.prefix(18)))\(q.count > 18 ? "…" : "")»") { if let u = settings.searchEngine.url(for: q) { browser.newTab().load(u) } },
                  .sep, .item("Вибрати все") { m.selectAll() }]
        } else if i.link.isEmpty && i.img.isEmpty {
            e += [.item("Назад", enabled: tab.canGoBack) { tab.goBack() },
                  .item("Вперед", enabled: tab.canGoForward) { tab.goForward() },
                  .item("Оновити") { tab.reload() },
                  .sep, .item("Вибрати все") { m.selectAll() }]
            if let u = tab.url { e += [.item("Поділитись…") { presentShare(u) }] }
        }
        if case .sep? = e.last { e.removeLast() }
        return e
    }
}

/// Панель закладок під адресним рядком: видна лише коли є закріплені закладки.
/// Значок і текст стоять в одному рядку з однаковою висотою рамки (20), тому відцентровані одне відносно одного.
struct BookmarksBar: View {
    static let height: CGFloat = 38
    @AppStorage("monitorTheme") private var theme = "system"
    @ObservedObject private var phone = PhoneStyle.shared
    private var light: Bool { MonitorTheme.isLight(theme, phone.light) }
    private var P: BarPalette { light ? .light : .dark }
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var browser: BrowserStore
    @EnvironmentObject var favorites: FavoritesStore

    /// Назва на панелі закладок — не довша за 25 символів (далі «…»).
    static let maxName = 25
    static func shortName(_ n: String) -> String { n.count > maxName ? String(n.prefix(maxName)) + "…" : n }
    static func width(_ f: Favorite) -> CGFloat { 16 + 20 + 8 + CGFloat(shortName(f.name).count) * 8.5 }
    /// Скільки закладок влізає; решта йде в меню «»».
    static func split(_ all: [Favorite]) -> (shown: [Favorite], hidden: [Favorite]) {
        let avail: CGFloat = 1920 - 28 - 40
        var used: CGFloat = 0, n = 0
        for f in all { let w = width(f) + 4; if used + w > avail { break }; used += w; n += 1 }
        return (Array(all.prefix(n)), Array(all.dropFirst(n)))
    }

    var body: some View {
        let (shown, hidden) = Self.split(favorites.pinnedItems)
        HStack(spacing: 4) {
            ForEach(shown) { f in BookmarkItem(f: f, mon: model.monitor) }
            if !hidden.isEmpty {
                Text("»").font(.system(size: 16, weight: .semibold)).foregroundStyle(P.grey)
                    .frame(width: 30, height: 30).background(browser.bmOverflow ? P.sel : .clear, in: RoundedRectangle(cornerRadius: 9))
                    .hit("bm-more", z: 1) { browser.bmOverflow = true }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 6).frame(maxWidth: .infinity).frame(height: Self.height)
        .background(P.band)
        .environment(\.colorScheme, light ? .light : .dark)
    }
}

private struct BookmarkItem: View {
    @AppStorage("monitorTheme") private var theme = "system"
    @ObservedObject private var phone = PhoneStyle.shared
    private var light: Bool { MonitorTheme.isLight(theme, phone.light) }
    private var P: BarPalette { light ? .light : .dark }
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var browser: BrowserStore
    @EnvironmentObject var favorites: FavoritesStore
    let f: Favorite
    @ObservedObject var mon: MonitorController
    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            FavIcon(f: f, size: 20).frame(width: 20, height: 20)
            Text(BookmarksBar.shortName(f.name)).font(.system(size: 14, weight: .medium)).foregroundStyle(P.row).lineLimit(1).frame(height: 20)
        }
        .padding(.horizontal, 8).frame(height: 30)
        .background(mon.hoverID == "bm-\(f.id)" ? P.sel : .clear, in: RoundedRectangle(cornerRadius: 9))
        .hit("bm-\(f.id)", z: 1, secondary: { favorites.menuPos = model.cursor.pos; favorites.menuID = f.id }) { if let u = URL(string: f.url) { browser.current.load(u) } }
    }
}

/// Закладки, що не влізли на панель.
struct BookmarkOverflow: View {
    @EnvironmentObject var browser: BrowserStore
    @EnvironmentObject var favorites: FavoritesStore
    var body: some View {
        let hidden = BookmarksBar.split(favorites.pinnedItems).hidden
        MonitorMenu(id: "bmo", entries: hidden.map { f in MenuEntry.item(f.name) { if let u = URL(string: f.url) { browser.current.load(u) } } },
                    pos: CGPoint(x: 1920 - 14, y: 98), trailing: true) { browser.bmOverflow = false }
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

/// Невидимий елемент у вікні телефона: iOS повідомляє його про зміну теми системи, і `PhoneStyle` оновлюється одразу, без таймера.
struct ThemeWatcher: UIViewRepresentable {
    final class WatchView: UIView {
        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
            registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (_: WatchView, _) in PhoneStyle.shared.update() }
        }
        required init?(coder: NSCoder) { fatalError() }
    }
    func makeUIView(context: Context) -> WatchView { WatchView() }
    func updateUIView(_ v: WatchView, context: Context) {}
}

extension View {
    /// Центр тексту в рядку = середина висоти великих літер шрифту (за метрикою шрифту), а не середина рядка з виносними елементами:
    /// так назва стоїть на одній осі зі значком. Застосовується до тексту поруч зі значками.
    func capCentered(size: CGFloat, weight: UIFont.Weight) -> some View {
        let cap = UIFont.systemFont(ofSize: size, weight: weight).capHeight
        return alignmentGuide(VerticalAlignment.center) { d in d[.firstTextBaseline] - cap / 2 }
    }
}
