import SwiftUI

struct Favorite: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var letter: String
    var color: [Double]   // r, g, b 0...1
    var url: String
    /// Показувати значок сайту замість літери (nil = літера).
    var siteIcon: Bool? = nil
    /// Закріплена на панелі закладок під адресним рядком (nil = ні).
    var pinned: Bool? = nil
    var swiftColor: Color { Color(red: color[0], green: color[1], blue: color[2]) }
}

final class FavoritesStore: ObservableObject {
    @Published var items: [Favorite] { didSet { save() } }
    @Published var history: [HistoryEntry] { didSet { scheduleSaveHistory() } }
    /// Меню правої кнопки на плитці (на моніторі) і вікно «Змінити закладку».
    @Published var menuID: UUID?
    @Published var menuPos: CGPoint = .zero
    @Published var draft: Favorite?
    /// Поле, у яке йде набір: 0 назва, 1 адреса, 2 літера.
    @Published var field = 0

    static let palette: [[Double]] = [c(72, 72, 78), c(255, 69, 58), c(255, 159, 10), c(255, 214, 10), c(48, 209, 88), c(10, 132, 255), c(191, 90, 242), c(255, 55, 95)]
    func startEdit(_ id: UUID) {
        guard let f = items.first(where: { $0.id == id }) else { return }
        draft = f; field = 0; menuID = nil
    }
    func cancelEdit() { draft = nil }
    func applyEdit() {
        guard var d = draft, let i = items.firstIndex(where: { $0.id == d.id }) else { draft = nil; return }
        var u = d.url.trimmingCharacters(in: .whitespaces)
        if !u.isEmpty, !u.contains("://") { u = "https://" + u }
        if !u.isEmpty { d.url = u }
        let host = URL(string: d.url)?.host ?? d.url
        if d.name.trimmingCharacters(in: .whitespaces).isEmpty { d.name = host }
        if d.letter.isEmpty { d.letter = String(d.name.prefix(1)).uppercased() }
        items[i] = d; draft = nil
    }
    func deleteDraft() { if let d = draft { items.removeAll { $0.id == d.id } }; draft = nil }
    func input(_ t: String) {
        guard var d = draft else { return }
        switch field {
        case 0: d.name += t
        case 1: d.url += t
        default: d.letter = String((d.letter + t).suffix(1)).uppercased()
        }
        draft = d
    }
    func backspace() {
        guard var d = draft else { return }
        switch field {
        case 0: if !d.name.isEmpty { d.name.removeLast() }
        case 1: if !d.url.isEmpty { d.url.removeLast() }
        default: d.letter = ""
        }
        draft = d
    }

    struct HistoryEntry: Identifiable, Codable, Equatable {
        var id = UUID()
        var title: String
        var url: String
        var date: Date
    }

    private static func c(_ r: Double, _ g: Double, _ b: Double) -> [Double] { [r / 255, g / 255, b / 255] }

    init() {
        if let data = UserDefaults.standard.data(forKey: "favorites"),
           let v = try? JSONDecoder().decode([Favorite].self, from: data) { items = v } else {
            items = [
                Favorite(name: "Apple", letter: "A", color: Self.c(35, 36, 40), url: "https://www.apple.com"),
                Favorite(name: "YouTube", letter: "Y", color: Self.c(255, 0, 0), url: "https://www.youtube.com"),
                Favorite(name: "GitHub", letter: "G", color: Self.c(36, 41, 46), url: "https://github.com"),
                Favorite(name: "Пошта", letter: "П", color: Self.c(10, 132, 255), url: "https://mail.google.com"),
                Favorite(name: "Карти", letter: "К", color: Self.c(52, 199, 89), url: "https://maps.google.com"),
                Favorite(name: "Новини", letter: "Н", color: Self.c(255, 69, 58), url: "https://news.google.com"),
                Favorite(name: "Wikipedia", letter: "W", color: Self.c(110, 110, 115), url: "https://www.wikipedia.org"),
                Favorite(name: "Netflix", letter: "N", color: Self.c(25, 25, 28), url: "https://www.netflix.com"),
            ]
        }
        if let data = UserDefaults.standard.data(forKey: "history"),
           let v = try? JSONDecoder().decode([HistoryEntry].self, from: data) { history = v } else { history = [] }
    }

    private func save() { if let d = try? JSONEncoder().encode(items) { UserDefaults.standard.set(d, forKey: "favorites") } }
    /// Історія пишеться не частіше за раз на 2 с (а не при кожній сторінці).
    private var historyWork: DispatchWorkItem?
    private func scheduleSaveHistory() {
        historyWork?.cancel()
        let w = DispatchWorkItem { [weak self] in self?.saveHistory() }
        historyWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: w)
    }
    private func saveHistory() { if let d = try? JSONEncoder().encode(history) { UserDefaults.standard.set(d, forKey: "history") } }

    func addHistory(title: String, url: String) {
        guard !url.isEmpty, url != "about:blank" else { return }
        history.removeAll { $0.url == url }
        history.insert(HistoryEntry(title: title.isEmpty ? url : title, url: url, date: Date()), at: 0)
        if history.count > 300 { history.removeLast(history.count - 300) }
    }

    var pinnedItems: [Favorite] { items.filter { $0.pinned == true } }
    func togglePin(_ id: UUID) {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return }
        items[i].pinned = items[i].pinned == true ? nil : true
    }
    /// Закріпити/відкріпити сторінку; якщо її ще нема у вибраному — додати вже закріпленою.
    func togglePin(url: String, name: String) {
        if let f = items.first(where: { $0.url == url }) { togglePin(f.id) }
        else { add(name: name, url: url); if let i = items.firstIndex(where: { $0.url == url }) { items[i].pinned = true } }
    }
    func contains(url: String) -> Bool { items.contains { $0.url == url } }
    func remove(url: String) { items.removeAll { $0.url == url } }

    func add(name: String, url: String) {
        guard !items.contains(where: { $0.url == url }) else { return }
        let l = String(name.prefix(1)).uppercased()
        items.append(Favorite(name: name, letter: l.isEmpty ? "★" : l, color: Self.c(72, 72, 78), url: url))
    }
}
