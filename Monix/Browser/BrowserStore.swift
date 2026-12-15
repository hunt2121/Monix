import SwiftUI
import Combine

struct PageMenuInfo { var pos: CGPoint; var link: String; var img: String; var sel: String; var edit: Bool }

final class BrowserStore: ObservableObject {
    @Published var tabs: [BrowserTab] = []
    @Published var selectedID: UUID?
    @Published var leftSidebar = false
    /// Меню кнопки «Поділитись» у браузері на моніторі.
    @Published var shareMenu = false
    /// Меню правої кнопки на сторінці (на моніторі).
    @Published var pageMenu: PageMenuInfo?
    /// Меню «»» панелі закладок (закладки, що не влізли).
    @Published var bmOverflow = false
    /// Відео розгорнуте на весь екран монітора: панелі браузера приховані.
    @Published var fullscreen = false

    private let settings: SettingsStore
    private let favorites: FavoritesStore
    private var bag = Set<AnyCancellable>()

    init(settings: SettingsStore, favorites: FavoritesStore) {
        self.settings = settings; self.favorites = favorites
        newTab(open: false)
        // Сайти бачать тему браузера: змінили «Тему» чи системну тему iPhone — оновлюємо всі вкладки
        // UserDefaults.didChange приходить на кожен запис (навіть повзунок швидкості): міняємо лише справжню зміну теми
        let applyTheme: () -> Void = { [weak self] in
            let style = MonitorTheme.webStyle()
            self?.tabs.forEach { if $0.webView.overrideUserInterfaceStyle != style { $0.webView.overrideUserInterfaceStyle = style } }
        }
        NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification).receive(on: DispatchQueue.main).sink { _ in applyTheme() }.store(in: &bag)
        PhoneStyle.shared.$light.dropFirst().receive(on: DispatchQueue.main).sink { _ in applyTheme() }.store(in: &bag)
        settings.$resolution.dropFirst().receive(on: DispatchQueue.main).sink { [weak self] r in self?.tabs.forEach { $0.applyScreen(r.size) } }.store(in: &bag)
    }

    var current: BrowserTab { tabs.first { $0.id == selectedID } ?? tabs[0] }

    @discardableResult
    func newTab(open: Bool = true) -> BrowserTab {
        let t = BrowserTab()
        let r = settings.resolution.size
        t.screenSize = r; t.initialSize = CGSize(width: r.width, height: r.height - 86)
        t.onNewTab = { [weak self] req in
            let nt = self?.newTab()
            if let u = req.url { nt?.load(u) }
        }
        t.onFullscreen = { [weak self, weak t] on in
            guard let self, let t, t.id == self.selectedID else { return }
            self.fullscreen = on
        }
        t.onCommit = { [weak self] tab in
            if let u = tab.url?.absoluteString { self?.favorites.addHistory(title: tab.title, url: u) }
        }
        t.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &bag)
        tabs.append(t); selectedID = t.id
        MemoryDiag.sample("нова вкладка (\(tabs.count))")
        if open, settings.homePage == .blank { t.load(URL(string: "about:blank")!) }
        return t
    }

    func select(_ id: UUID) { MemoryDiag.sample("перемкнуто"); if fullscreen { current.exitFullscreen(); fullscreen = false }; selectedID = id }

    func close(_ id: UUID) {
        if fullscreen, id == selectedID { fullscreen = false }
        guard let i = tabs.firstIndex(where: { $0.id == id }) else { return }
        tabs[i].dropThumbnail()
        tabs.remove(at: i)
        MemoryDiag.sample("закрито (\(tabs.count))")
        if tabs.isEmpty { newTab(open: false) }
        else if selectedID == id { selectedID = tabs[min(i, tabs.count - 1)].id }
    }

    /// Адреса або пошуковий запит.
    func resolve(_ input: String) -> URL? {
        let s = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return nil }
        if s.contains("://"), let u = URL(string: s) { return u }
        if !s.contains(" "), s.contains("."), let u = URL(string: "https://" + s) { return u }
        return settings.searchEngine.url(for: s)
    }

    func go(_ input: String) { if let u = resolve(input) { current.load(u) } }
    func goHome() { current.webView.stopLoading(); current.url = nil; current.title = "" }
}
