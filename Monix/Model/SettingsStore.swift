import SwiftUI

enum Resolution: String, CaseIterable, Identifiable {
    case p720 = "720p", p1080 = "1080p", p1440 = "1440p", p4k = "4K"
    var id: String { rawValue }
    var size: CGSize {
        switch self {
        case .p720: return CGSize(width: 1280, height: 720)
        case .p1080: return CGSize(width: 1920, height: 1080)
        case .p1440: return CGSize(width: 2560, height: 1440)
        case .p4k: return CGSize(width: 3840, height: 2160)
        }
    }
}

enum SearchEngine: String, CaseIterable, Identifiable {
    case google = "Google", bing = "Bing", duck = "DuckDuckGo"
    var id: String { rawValue }
    func url(for q: String) -> URL? {
        let e = q.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? q
        switch self {
        case .google: return URL(string: "https://www.google.com/search?q=\(e)")
        case .bing: return URL(string: "https://www.bing.com/search?q=\(e)")
        case .duck: return URL(string: "https://duckduckgo.com/?q=\(e)")
        }
    }
}

enum HomePage: String, CaseIterable, Identifiable {
    case favorites = "Вибране", blank = "Порожня"
    var id: String { rawValue }
}

final class SettingsStore: ObservableObject {
    private let d = UserDefaults.standard
    @Published var cursorScale: Int { didSet { d.set(cursorScale, forKey: "cursorScale") } }
    @Published var cursorSpeed: Double { didSet { d.set(cursorSpeed, forKey: "cursorSpeed") } }
    @Published var scrollSpeed: Double { didSet { d.set(scrollSpeed, forKey: "scrollSpeed") } }
    @Published var reverseScroll: Bool { didSet { d.set(reverseScroll, forKey: "reverseScroll") } }
    @Published var searchEngine: SearchEngine { didSet { d.set(searchEngine.rawValue, forKey: "engine") } }
    @Published var homePage: HomePage { didSet { d.set(homePage.rawValue, forKey: "home") } }
    @Published var resolution: Resolution { didSet { d.set(resolution.rawValue, forKey: "res") } }
    @Published var backgroundPlayback: Bool {
        didSet { d.set(backgroundPlayback, forKey: "bg"); BackgroundAudio.shared.setEnabled(backgroundPlayback) }
    }

    init() {
        cursorScale = d.object(forKey: "cursorScale") as? Int ?? 2
        cursorSpeed = d.object(forKey: "cursorSpeed") as? Double ?? 0.45
        scrollSpeed = d.object(forKey: "scrollSpeed") as? Double ?? 0.3
        reverseScroll = d.bool(forKey: "reverseScroll")
        searchEngine = SearchEngine(rawValue: d.string(forKey: "engine") ?? "") ?? .google
        homePage = HomePage(rawValue: d.string(forKey: "home") ?? "") ?? .favorites
        resolution = Resolution(rawValue: d.string(forKey: "res") ?? "") ?? .p1080
        backgroundPlayback = d.object(forKey: "bg") as? Bool ?? true
    }
}
