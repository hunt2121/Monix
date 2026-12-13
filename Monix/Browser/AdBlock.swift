import WebKit

/// Блокування реклами: скрипт для YouTube (чистить відповіді плеєра від рекламних блоків) і мережеві правила для рекламних доменів.
/// Скрипт і правила лежать у `Monix/Resources` і вшиті в застосунок; при запуску застосунок перевіряє, чи в репозиторії є свіжіша версія,
/// і зберігає її (діє з наступного запуску). Так реакцію на зміни YouTube можна випустити без нової збірки.
enum AdBlock {
    private static let base = "https://raw.githubusercontent.com/hunt2121/Monix/main/Monix/Resources/"
    private static let checkInterval: TimeInterval = 6 * 3600

    private static var dir: URL {
        let d = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("adblock", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }
    private static func cached(_ name: String) -> String? { try? String(contentsOf: dir.appendingPathComponent(name), encoding: .utf8) }
    private static func bundled(_ name: String, _ ext: String) -> String {
        Bundle.main.url(forResource: name, withExtension: ext).flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? (ext == "json" ? "[]" : "")
    }

    /// Скрипт YouTube: свіжа копія з кешу, інакше вшита.
    static var youtube: String { cached("adblock-youtube.js") ?? bundled("adblock-youtube", "js") }
    static var rules: String { cached("adblock-rules.json") ?? bundled("adblock-rules", "json") }

    static var list: WKContentRuleList?
    private static var started = false
    static let ready = Notification.Name("MonixAdRulesReady")

    static func prepare() {
        guard !started else { return }
        started = true
        compile(rules) { l in
            if let l { list = l; NotificationCenter.default.post(name: ready, object: nil) }
            else { compile(bundled("adblock-rules", "json")) { b in list = b; NotificationCenter.default.post(name: ready, object: nil) } }
        }
        update()
    }

    private static func compile(_ json: String, _ done: @escaping (WKContentRuleList?) -> Void) {
        WKContentRuleListStore.default().compileContentRuleList(forIdentifier: "monix-ads", encodedContentRuleList: json) { l, _ in
            DispatchQueue.main.async { done(l) }
        }
    }

    static func attach(to controller: WKUserContentController) {
        prepare()
        if let l = list { controller.add(l); return }
        var token: NSObjectProtocol?
        token = NotificationCenter.default.addObserver(forName: ready, object: nil, queue: .main) { [weak controller] _ in
            if let l = list { controller?.add(l) }
            if let t = token { NotificationCenter.default.removeObserver(t) }
        }
    }

    // MARK: оновлення

    /// Перевіряє нову версію скрипта й правил (не частіше разу на 6 годин). Некоректні або порожні файли відкидаються.
    static func update(force: Bool = false) {
        let key = "adblock.lastCheck"
        let last = UserDefaults.standard.double(forKey: key)
        if !force, Date().timeIntervalSince1970 - last < checkInterval { return }
        fetch("adblock-youtube.js") { text in
            guard let t = text, t.utf8.count > 1000, t.utf8.count < 300_000, t.contains("__mxab") else { return }
            if t != cached("adblock-youtube.js") { try? t.write(to: dir.appendingPathComponent("adblock-youtube.js"), atomically: true, encoding: .utf8) }
            UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: key)
        }
        fetch("adblock-rules.json") { text in
            guard let t = text, t.utf8.count > 10, t.utf8.count < 2_000_000, t != cached("adblock-rules.json") else { return }
            // Перевірка: правила мають скомпілюватись; інакше лишаємо попередні.
            WKContentRuleListStore.default().compileContentRuleList(forIdentifier: "monix-ads-check", encodedContentRuleList: t) { l, _ in
                if l != nil { try? t.write(to: dir.appendingPathComponent("adblock-rules.json"), atomically: true, encoding: .utf8) }
            }
        }
    }

    private static func fetch(_ name: String, _ done: @escaping (String?) -> Void) {
        guard let url = URL(string: base + name) else { return done(nil) }
        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        req.setValue("Monix", forHTTPHeaderField: "User-Agent")
        URLSession.shared.dataTask(with: req) { data, resp, _ in
            guard let data, (resp as? HTTPURLResponse)?.statusCode == 200, let s = String(data: data, encoding: .utf8) else { return done(nil) }
            done(s)
        }.resume()
    }
}
