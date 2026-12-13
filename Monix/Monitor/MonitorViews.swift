import SwiftUI
import WebKit

private enum MC {
    static let bar = Color(red: 236 / 255, green: 236 / 255, blue: 238 / 255)
    static let field = Color(red: 221 / 255, green: 221 / 255, blue: 224 / 255)
    static let ink = Color(red: 29 / 255, green: 29 / 255, blue: 31 / 255)
    static let grey = Color(red: 110 / 255, green: 110 / 255, blue: 118 / 255)
    static let side = Color(red: 240 / 255, green: 240 / 255, blue: 243 / 255)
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
                    .environment(\.monitorScale, k)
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
                MonitorToolbar(tab: tab); MonitorTabStrip()
                HStack(spacing: 0) {
                    if browser.leftSidebar { LeftSidebar() }
                    ZStack {
                        if tab.isStart { StartPage() } else { WebHost(tab: tab).id(tab.id) }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                    .hit("content")
                    if browser.rightSidebar { RightSidebar() }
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

private struct MonitorScaleKey: EnvironmentKey { static let defaultValue: CGFloat = 1 }
extension EnvironmentValues {
    /// Скільки точок реального екрана припадає на одну логічну точку монітора (1920×1080 тощо).
    var monitorScale: CGFloat {
        get { self[MonitorScaleKey.self] }
        set { self[MonitorScaleKey.self] = newValue }
    }
}

/// Контейнер вебвʼю. Сторінка верстається в логічних CSS-пікселях (роздільність із налаштувань),
/// але малюється в реальних пікселях екрана: вебвʼю робиться в k разів більшим (pageZoom = k)
/// і зменшується зворотним масштабом, який гасить масштаб SwiftUI. Так 1080p-розкладка на 4K-екрані — чітка (DPR ×2).
final class WebContainer: UIView {
    var web: WKWebView? { didSet { oldValue?.removeFromSuperview(); if let w = web { addSubview(w); w.layer.anchorPoint = .zero; setNeedsLayout() } } }
    var k: CGFloat = 1 { didSet { if oldValue != k { setNeedsLayout() } } }
    override func layoutSubviews() {
        super.layoutSubviews()
        guard let w = web, bounds.width > 0, k > 0 else { return }
        w.transform = .identity
        w.bounds = CGRect(x: 0, y: 0, width: bounds.width * k, height: bounds.height * k)
        w.layer.position = .zero
        w.transform = CGAffineTransform(scaleX: 1 / k, y: 1 / k)
        if abs(w.pageZoom - k) > 0.001 { w.pageZoom = k }
    }
}

struct WebHost: UIViewRepresentable {
    let tab: BrowserTab
    @Environment(\.monitorScale) private var k
    func makeUIView(context: Context) -> WebContainer {
        let c = WebContainer(); c.clipsToBounds = true; c.web = tab.webView; c.k = k; return c
    }
    func updateUIView(_ v: WebContainer, context: Context) { v.k = k }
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
            .frame(width: focus ? 760 : 600, height: 32)
            .background(MC.field, in: RoundedRectangle(cornerRadius: 9))
            .overlay(RoundedRectangle(cornerRadius: 9).stroke(Theme.blue, lineWidth: focus ? 2 : 0))
            .overlay(alignment: .trailing) {
                if !focus { Image(systemName: tab.isLoading ? "xmark" : "arrow.clockwise").font(.system(size: 12, weight: .semibold)).foregroundStyle(MC.grey).padding(.trailing, 12) }
            }
            .hit("url", z: 1) { model.route = .search }
            HStack(spacing: 0) {
                Spacer()
                icon("square.and.arrow.up", id: "share") {
                    if let u = tab.url { UIPasteboard.general.string = u.absoluteString }
                }
                icon("plus", id: "newtab") { browser.newTab() }.padding(.leading, 22)
                Button(action: {}) { TabsGlyph(color: MC.grey, u: 0.9) }.buttonStyle(.plain).padding(.leading, 22).padding(.trailing, 20)
                    .hit("tabsbtn", z: 1) { browser.rightSidebar.toggle() }
            }
        }
        .frame(height: 52)
        .overlay(alignment: .bottom) { Rectangle().fill(MC.line).frame(height: 1) }
    }

    private func icon(_ n: String, id: String, on: Bool = false, dim: Bool = false, action: @escaping () -> Void) -> some View {
        Image(systemName: n).font(.system(size: 17, weight: .regular))
            .foregroundStyle(MC.grey.opacity(dim ? 0.4 : 1))
            .frame(width: 30, height: 30)
            .background(on ? MC.field : .clear, in: RoundedRectangle(cornerRadius: 6))
            .hit(id, z: 1, action: action)
    }
}

struct MonitorTabStrip: View {
    @EnvironmentObject var browser: BrowserStore
    var body: some View {
        HStack(spacing: 0) {
            ForEach(browser.tabs) { t in
                TabStripItem(tab: t, active: t.id == browser.selectedID)
            }
        }
        .padding(.horizontal, 10).frame(height: 34)
        .background(Color(red: 226 / 255, green: 226 / 255, blue: 229 / 255))
        .overlay(alignment: .bottom) { Rectangle().fill(MC.line).frame(height: 1) }
    }
}

struct TabStripItem: View {
    @EnvironmentObject var browser: BrowserStore
    @ObservedObject var tab: BrowserTab
    var active: Bool
    var body: some View {
        ZStack {
            if active { RoundedRectangle(cornerRadius: 7).fill(Color(red: 250 / 255, green: 250 / 255, blue: 252 / 255)).padding(.vertical, 4).padding(.horizontal, 2) }
            Text(tab.displayTitle).font(.system(size: 13, weight: active ? .medium : .regular)).foregroundStyle(MC.ink).lineLimit(1).padding(.horizontal, 28)
            if active {
                HStack { Image(systemName: "xmark").font(.system(size: 9, weight: .bold)).foregroundStyle(MC.grey).padding(.leading, 12); Spacer() }
                    .hit("closeTab-\(tab.id)", z: 2) { browser.close(tab.id) }
            }
        }
        .frame(maxWidth: .infinity)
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
                Text(f.name).font(.system(size: 16, weight: .medium)).foregroundStyle(MC.ink)
                    .padding(.leading, 22).frame(maxWidth: .infinity, alignment: .leading).frame(height: 40)
                    .background(MC.field.opacity(0), in: RoundedRectangle(cornerRadius: 9))
                    .padding(.horizontal, 18).padding(.bottom, 12)
                    .hit("bm-\(f.id)", z: 1) { if let u = URL(string: f.url) { browser.current.load(u) } }
            }
            Spacer()
        }
        .frame(width: 320).frame(maxHeight: .infinity, alignment: .top).background(MC.side)
        .overlay(alignment: .trailing) { Rectangle().fill(MC.line).frame(width: 1) }
    }
}

struct RightSidebar: View {
    @EnvironmentObject var browser: BrowserStore
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Вкладки").font(.system(size: 20, weight: .bold)).foregroundStyle(MC.ink).padding(.leading, 24).padding(.top, 20).padding(.bottom, 14)
            ForEach(browser.tabs) { t in SideTabCard(tab: t, selected: t.id == browser.selectedID).padding(.horizontal, 14).padding(.bottom, 10) }
            Spacer()
        }
        .frame(width: 340).frame(maxHeight: .infinity, alignment: .top).background(MC.side)
        .overlay(alignment: .leading) { Rectangle().fill(MC.line).frame(width: 1) }
    }
}

struct SideTabCard: View {
    @EnvironmentObject var browser: BrowserStore
    @ObservedObject var tab: BrowserTab
    var selected: Bool
    var body: some View {
        HStack(spacing: 14) {
            Group {
                if let i = tab.thumbnail { Image(uiImage: i).resizable().scaledToFill() } else { MC.field }
            }.frame(width: 64, height: 46).clipShape(RoundedRectangle(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 2) {
                Text(tab.displayTitle).font(.system(size: 16, weight: .medium)).foregroundStyle(MC.ink).lineLimit(1)
                Text(tab.host).font(.system(size: 13)).foregroundStyle(MC.grey).lineLimit(1)
            }
            Spacer()
            Image(systemName: "xmark").font(.system(size: 12, weight: .bold)).foregroundStyle(MC.grey)
                .frame(width: 30, height: 30).hit("sideclose-\(tab.id)", z: 3) { browser.close(tab.id) }
        }
        .padding(.horizontal, 12).frame(height: 66)
        .background(selected ? Color.white : .clear, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.blue, lineWidth: selected ? 2 : 0))
        .hit("sidetab-\(tab.id)", z: 2) { browser.select(tab.id) }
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
        .allowsHitTesting(false)
    }
}
