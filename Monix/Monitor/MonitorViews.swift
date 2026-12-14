import SwiftUI
import WebKit

private enum MC {
    static let bar = Color(red: 248 / 255, green: 248 / 255, blue: 250 / 255)
    static let field = Color(red: 221 / 255, green: 221 / 255, blue: 224 / 255)
    static let ink = Color(red: 29 / 255, green: 29 / 255, blue: 31 / 255)
    static let grey = Color(red: 110 / 255, green: 110 / 255, blue: 118 / 255)
    static let side = Color(red: 240 / 255, green: 240 / 255, blue: 243 / 255).opacity(0.96)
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
            VStack(spacing: 0) {
                if !(browser.fullscreen && BrowserTab.hidePanelsInFullscreen) { MonitorToolbar(tab: tab); if browser.tabs.count > 1 { MonitorTabStrip() } }
                HStack(spacing: 0) {
                    if browser.leftSidebar, !(browser.fullscreen && BrowserTab.hidePanelsInFullscreen) { LeftSidebar() }
                    ZStack {
                        if tab.isStart { StartPage() } else { WebHost(tab: tab).id(tab.id) }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                    .hit("content")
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
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var browser: BrowserStore
    @ObservedObject var tab: BrowserTab

    var body: some View {
        let focus = model.route == .search
        ZStack {
            MC.bar
            HStack(spacing: 0) {
                icon("sidebar.left", id: "sidebar", on: browser.leftSidebar) { browser.leftSidebar.toggle() }.padding(.leading, 12)
                icon("chevron.left", id: "back", dim: !tab.canGoBack && tab.url == nil) { tab.goBack() }.padding(.leading, 14)
                icon("chevron.right", id: "fwd", dim: !tab.canGoForward) { tab.goForward() }
                Spacer()
            }
            HStack(spacing: 8) {
                if focus { Text("Пошук або адреса").foregroundStyle(MC.grey) }
                else {
                    if tab.url != nil { Image(systemName: "lock.fill").font(.system(size: 11)).foregroundStyle(MC.grey) }
                    Text(tab.host.isEmpty ? "Пошук або адреса" : tab.host).font(.system(size: 15, weight: .medium)).foregroundStyle(tab.host.isEmpty ? MC.grey : MC.ink)
                }
            }
            .frame(width: focus ? 760 : 600, height: 36)
            .background(alignment: .leading) {
                ZStack(alignment: .leading) {
                    MC.urlField
                    if tab.isLoading && !focus { Theme.blue.opacity(0.16).frame(width: (focus ? 760 : 600) * CGFloat(max(tab.progress, 0.08))) }
                }
                .clipShape(RoundedRectangle(cornerRadius: 18))
            }
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(Theme.blue, lineWidth: focus ? 2 : 0))
            .overlay(alignment: .trailing) {
                if !focus { Image(systemName: tab.isLoading ? "xmark" : "arrow.clockwise").font(.system(size: 12, weight: .semibold)).foregroundStyle(MC.grey).padding(.trailing, 14) }
            }
            .hit("url", z: 1) { model.route = .search }
            HStack(spacing: 0) {
                Spacer()
                icon("square.and.arrow.up", id: "share") {
                    if let u = tab.url { UIPasteboard.general.string = u.absoluteString }
                }
                icon("plus", id: "newtab") { browser.newTab() }.padding(.leading, 22)
                Button(action: {}) { TabsGlyph(color: MC.grey, u: 0.9) }.buttonStyle(.plain).padding(.leading, 22).padding(.trailing, 20)
                    .hit("tabsbtn", z: 1) { browser.current.snapshot(size: .zero); model.route = .tabs }
            }
        }
        .frame(height: 60)
        .overlay(alignment: .bottom) { Rectangle().fill(MC.line).frame(height: 1) }
    }

    private func icon(_ n: String, id: String, on: Bool = false, dim: Bool = false, action: @escaping () -> Void) -> some View {
        Image(systemName: n).font(.system(size: 17, weight: .regular))
            .foregroundStyle(MC.grey.opacity(dim ? 0.4 : 1))
            .frame(width: 34, height: 34)
            .background(on ? MC.urlField : .clear, in: Circle())
            .hit(id, z: 1, action: action)
    }
}

struct MonitorTabStrip: View {
    @EnvironmentObject var browser: BrowserStore
    var body: some View {
        HStack(spacing: 8) {
            ForEach(browser.tabs) { t in
                TabStripItem(tab: t, active: t.id == browser.selectedID)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16).frame(height: 44)
        .background(MC.bar)
        .overlay(alignment: .bottom) { Rectangle().fill(MC.line).frame(height: 1) }
    }
}

struct TabStripItem: View {
    @EnvironmentObject var browser: BrowserStore
    @ObservedObject var tab: BrowserTab
    var active: Bool
    var body: some View {
        HStack(spacing: 8) {
            SiteTile(host: tab.host.isEmpty ? tab.displayTitle : tab.host, size: 18)
            Text(tab.displayTitle).font(.system(size: 13.5, weight: .medium)).foregroundStyle(active ? MC.ink : MC.grey).lineLimit(1)
            Spacer(minLength: 0)
            Image(systemName: "xmark").font(.system(size: 10, weight: .bold)).foregroundStyle(MC.grey)
                .frame(width: 22, height: 22)
                .hit("closeTab-\(tab.id)", z: 2) { browser.close(tab.id) }
        }
        .padding(.horizontal, 12).frame(width: 260, height: 34)
        .background(active ? Color.white : Color.white.opacity(0.35), in: Capsule())
        .shadow(color: .black.opacity(active ? 0.12 : 0), radius: 4, y: 1)
        .hit("tab-\(tab.id)", z: 1) { browser.select(tab.id) }
    }
}

struct LeftSidebar: View {
    @EnvironmentObject var browser: BrowserStore
    @EnvironmentObject var favorites: FavoritesStore
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Закладки").font(.system(size: 20, weight: .bold)).foregroundStyle(MC.ink).padding(.leading, 24).padding(.top, 20).padding(.bottom, 14)
            ForEach(favorites.items) { f in
                HStack(spacing: 12) {
                    SiteTile(host: f.name, size: 24)
                    Text(f.name).font(.system(size: 15, weight: .medium)).foregroundStyle(MC.ink)
                }
                    .padding(.leading, 12).frame(maxWidth: .infinity, alignment: .leading).frame(height: 40)
                    .background(MC.field.opacity(0), in: RoundedRectangle(cornerRadius: 14))
                    .padding(.horizontal, 14).padding(.bottom, 4)
                    .hit("bm-\(f.id)", z: 1) { if let u = URL(string: f.url) { browser.current.load(u) } }
            }
            Spacer()
        }
        .frame(width: 300).frame(maxHeight: .infinity, alignment: .top).background(MC.side)
        .overlay(alignment: .trailing) { Rectangle().fill(MC.line).frame(width: 1) }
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
