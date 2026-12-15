import SwiftUI
import WebKit
import JavaScriptCore

/// Блокування реклами.
/// 1) Вшиті: скрипт для YouTube, невеликий список рекламних доменів, перетворювач списків і рушій скриптлетів (Monix/Resources).
/// 2) Під час роботи застосунок завантажує відкриті списки (uBlock Origin: filters, quick-fixes; EasyList), перетворює їх у правила WebKit
///    і набір скриптлетів та зберігає. Нове діє з наступного запуску. Не частіше разу на 6 годин.
/// 3) Скрипти й перетворювач теж оновлюються з репозиторію Monix без нової збірки.
/// Прогрес блокування реклами для екрана налаштувань: завантаження списків і компіляція правил.
final class AdBlockProgress: ObservableObject {
    static let shared = AdBlockProgress()
    enum Compile { case idle, running, done, failed }
    @Published var listsTotal = 0
    @Published var listsLoaded = 0
    @Published var compile: Compile
    @Published var rules: Int
    @Published var updating = false
    private init() {
        let n = UserDefaults.standard.integer(forKey: "adblock.rules")
        rules = n
        compile = n > 0 ? .done : .idle
    }
}

enum AdBlock {
    private static let own = "https://raw.githubusercontent.com/hunt2121/Monix/main/Monix/Resources/"
    private static let sources: [(name: String, url: String)] = [
        ("adguard-base", "https://raw.githubusercontent.com/AdguardTeam/FiltersRegistry/master/filters/filter_2_Base/filter.txt"),
        ("adguard-annoyances", "https://raw.githubusercontent.com/AdguardTeam/FiltersRegistry/master/filters/filter_14_Annoyances/filter.txt"),
        ("adguard-ru", "https://raw.githubusercontent.com/AdguardTeam/FiltersRegistry/master/filters/filter_1_Russian/filter.txt"),
        ("adguard-uk", "https://raw.githubusercontent.com/AdguardTeam/FiltersRegistry/master/filters/filter_23_Ukrainian/filter.txt"),
        ("adguard-de", "https://raw.githubusercontent.com/AdguardTeam/FiltersRegistry/master/filters/filter_6_German/filter.txt"),
        ("adguard-fr", "https://raw.githubusercontent.com/AdguardTeam/FiltersRegistry/master/filters/filter_16_French/filter.txt"),
        ("adguard-es", "https://raw.githubusercontent.com/AdguardTeam/FiltersRegistry/master/filters/filter_9_Spanish/filter.txt"),
        ("adguard-nl", "https://raw.githubusercontent.com/AdguardTeam/FiltersRegistry/master/filters/filter_8_Dutch/filter.txt"),
    ]
    private static let converterVersion = 8
    private static let checkInterval: TimeInterval = 6 * 3600
    private static let q = DispatchQueue(label: "monix.adblock", qos: .utility)

    private static var dir: URL {
        let d = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("adblock", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }
    private static func cached(_ name: String) -> String? { try? String(contentsOf: dir.appendingPathComponent(name), encoding: .utf8) }
    private static func save(_ text: String, _ name: String) { try? text.write(to: dir.appendingPathComponent(name), atomically: true, encoding: .utf8) }
    private static func bundled(_ name: String, _ ext: String) -> String {
        Bundle.main.url(forResource: name, withExtension: ext).flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? (ext == "json" ? "[]" : "")
    }
    private static func resource(_ name: String, _ ext: String) -> String { cached("\(name).\(ext)") ?? bundled(name, ext) }

    /// Скрипт YouTube (кеш або вшитий).
    static var youtube: String { resource("adblock-youtube", "js") }
    /// Рушій скриптлетів із даними зі списків: `window.__mxSL = [...]` + код рушія.
    static var scriptlets: String { "window.__mxSL=" + (cached("scriptlets.json") ?? "[]") + ";\n" + resource("adblock-engine", "js") }

    // MARK: правила WebKit
    private static var lists: [WKContentRuleList] = []
    private static var started = false
    static let ready = Notification.Name("MonixAdRulesReady")

    static func prepare() {
        guard !started else { return }
        started = true
        let store = WKContentRuleListStore.default()
        var pending = 3
        func done() { pending -= 1; if pending == 0 { loaded = true; NotificationCenter.default.post(name: ready, object: nil) } }
        // Вшитий невеликий список.
        store?.compileContentRuleList(forIdentifier: "monix-ads", encodedContentRuleList: resource("adblock-rules", "json")) { l, _ in
            DispatchQueue.main.async { if let l { lists.append(l) }; done() }
        }
        // Великий список, зібраний із завантажених фільтрів (вже скомпільований раніше).
        store?.lookUpContentRuleList(forIdentifier: "monix-filters") { l, _ in
            DispatchQueue.main.async { if let l { lists.append(l) }; done() }
        }
        // Косметичні правила (вирізання порожніх місць) окремим списком: один список WebKit тримає до 150 000 правил.
        store?.lookUpContentRuleList(forIdentifier: "monix-cosmetic") { l, _ in
            DispatchQueue.main.async { if let l { lists.append(l) }; done() }
        }
        update()
    }

    private static var loaded = false
    /// Стан блокування для діагностики (Налаштування → Діагностика): які списки завантажено і чи скомпільовано правила.
    private(set) static var status = UserDefaults.standard.string(forKey: "adblock.status") ?? "блокування: ще не оновлювалось"
    private static func setStatus(_ t: String) {
        UserDefaults.standard.set(t, forKey: "adblock.status")
        DispatchQueue.main.async { status = t; AdBlockProgress.shared.objectWillChange.send() }
    }

    static func attach(to controller: WKUserContentController) {
        prepare()
        if loaded { lists.forEach { controller.add($0) }; return }
        var token: NSObjectProtocol?
        token = NotificationCenter.default.addObserver(forName: ready, object: nil, queue: .main) { [weak controller] _ in
            lists.forEach { controller?.add($0) }
            if let t = token { NotificationCenter.default.removeObserver(t) }
        }
    }

    // MARK: оновлення
    static func update(force: Bool = false) {
        // Ключ залежить від кількості списків: після додавання нового списку (RU AdList) перевірка не чекає 6 годин.
        let key = "adblock.lastCheck.\(sources.count)"
        // Версія перетворювача: після зміни (ліміт правил) списки перебудовуються одразу, а не через 6 годин.
        let verOK = UserDefaults.standard.integer(forKey: "adblock.ver") == converterVersion
        if !force, verOK, UserDefaults.standard.integer(forKey: "adblock.rules") > 0, Date().timeIntervalSince1970 - UserDefaults.standard.double(forKey: key) < checkInterval { return }
        let pg = AdBlockProgress.shared
        DispatchQueue.main.async { pg.updating = true; pg.listsTotal = sources.count; pg.listsLoaded = 0 }
        q.async {
            // 1) власні файли з репозиторію
            let ownFiles = ["adblock-youtube.js", "adblock-engine.js", "adblock-convert.js", "adblock-rules.json"]
            var changed = false
            let g = DispatchGroup()
            var got: [String: String] = [:]
            let lock = NSLock()
            for f in ownFiles {
                g.enter(); fetch(own + f) { t in lock.lock(); got[f] = t; lock.unlock(); g.leave() }
            }
            for s in sources {
                g.enter(); fetch(s.url) { t in lock.lock(); got[s.name] = t; lock.unlock(); if t != nil { DispatchQueue.main.async { pg.listsLoaded += 1 } }; g.leave() }
            }
            g.wait()
            for f in ownFiles {
                guard let t = got[f], t.utf8.count > 10, t.utf8.count < 400_000 else { continue }
                if f == "adblock-youtube.js", !t.contains("__mxab") { continue }
                if t != cached(f) { save(t, f); changed = true }
            }
            var inputs: [[String: String]] = []
            for s in sources {
                if let t = got[s.name], t.utf8.count > 1000, t.utf8.count < 20_000_000 {
                    if t != cached(s.name + ".txt") { save(t, s.name + ".txt"); changed = true }
                }
                if let t = cached(s.name + ".txt") { inputs.append(["name": s.name, "text": t]) }
            }
            cleanupObsolete()
            DispatchQueue.main.async { pg.updating = false }
            if got.isEmpty { setStatus("блокування: списки не завантажились (немає мережі?)"); return }
            setStatus("блокування: завантажено " + sources.filter { got[$0.name] != nil }.map(\.name).joined(separator: ", "))
            if inputs.isEmpty { setStatus("блокування: немає жодного списку (завантажено: " + sources.filter { got[$0.name] != nil }.map(\.name).joined(separator: ", ") + "); перевірте мережу"); DispatchQueue.main.async { pg.compile = .failed }; return }
            // Якщо скомпільованих правил ще немає, будуємо їх навіть коли списки не змінились.
            guard changed || !verOK || cached("scriptlets.json") == nil || UserDefaults.standard.integer(forKey: "adblock.rules") == 0 else {
                UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: key); return
            }
            DispatchQueue.main.async { pg.compile = .running }
            build(inputs)
        }
    }

    /// Старі правила зникають: видаляємо завантажені файли списків, яких немає в переліку `sources`, і застарілі скомпільовані набори WebKit.
    private static func cleanupObsolete() {
        let keep = Set(sources.map { $0.name + ".txt" })
        if let files = try? FileManager.default.contentsOfDirectory(atPath: dir.path) {
            for f in files where f.hasSuffix(".txt") && !keep.contains(f) { try? FileManager.default.removeItem(at: dir.appendingPathComponent(f)) }
        }
        let known: Set<String> = ["monix-ads", "monix-filters", "monix-cosmetic"]
        WKContentRuleListStore.default()?.getAvailableContentRuleListIdentifiers { ids in
            for id in ids ?? [] where id.hasPrefix("monix") && !known.contains(id) { WKContentRuleListStore.default()?.removeContentRuleList(forIdentifier: id) { _ in } }
        }
    }

    private static func fetch(_ urlString: String, _ done: @escaping (String?) -> Void) {
        guard let url = URL(string: urlString) else { return done(nil) }
        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30)
        req.setValue("Monix", forHTTPHeaderField: "User-Agent")
        URLSession.shared.dataTask(with: req) { data, resp, _ in
            guard let data, (resp as? HTTPURLResponse)?.statusCode == 200, let s = String(data: data, encoding: .utf8) else { return done(nil) }
            done(s)
        }.resume()
    }

    /// Перетворення списків (JavaScriptCore) → правила WebKit + скриптлети.
    private static func build(_ inputs: [[String: String]]) {
        var jsError = ""
        func fail(_ why: String) { setStatus("блокування: " + why); DispatchQueue.main.async { AdBlockProgress.shared.compile = .failed } }
        guard let ctx = JSContext() else { fail("немає JavaScriptCore"); return }
        ctx.exceptionHandler = { _, e in jsError = e?.toString() ?? "?" }
        ctx.evaluateScript(resource("adblock-convert", "js"))
        guard let fn = ctx.objectForKeyedSubscript("convert"), !fn.isUndefined,
              let data = try? JSONSerialization.data(withJSONObject: inputs), let json = String(data: data, encoding: .utf8),
              let out = fn.call(withArguments: [json])?.toString(), let od = out.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: od) as? [String: Any] else { fail("перетворення списків не вдалось" + (jsError.isEmpty ? "" : ": " + jsError)); return }
        let net = obj["net"] as? [Any] ?? [], exc = obj["exc"] as? [Any] ?? [], cos = obj["cosmetic"] as? [Any] ?? []
        if let sl = obj["scriptlets"], let d = try? JSONSerialization.data(withJSONObject: sl), let s = String(data: d, encoding: .utf8) { save(s, "scriptlets.json") }
        // Мережеві правила й винятки: один список; косметичні: другий (окремо, щоб кожен вмістився в ліміт WebKit).
        let attempts: [[Any]] = [net + exc, Array(net.prefix(10000)) + Array(exc.prefix(1000))]
        let store = WKContentRuleListStore.default()
        var lastErr = ""
        func compileCosmetic(_ filtersCount: Int, _ attemptNo: Int) {
            func finish(_ cosOK: Bool) {
                let n = filtersCount + (cosOK ? cos.count : 0)
                UserDefaults.standard.set(n, forKey: "adblock.rules")
                UserDefaults.standard.set(converterVersion, forKey: "adblock.ver")
                UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: "adblock.lastCheck.\(sources.count)")
                DispatchQueue.main.async { AdBlockProgress.shared.rules = n; AdBlockProgress.shared.compile = .done }
                setStatus("блокування: правила скомпільовано (спроба \(attemptNo), net \(net.count), exc \(exc.count), cos \(cos.count)\(cosOK ? "" : ", косметичні не прийнято: " + lastErr)); діють після перезапуску")
            }
            guard let d = try? JSONSerialization.data(withJSONObject: cos), let cs = String(data: d, encoding: .utf8) else { return finish(false) }
            store?.compileContentRuleList(forIdentifier: "monix-cosmetic", encodedContentRuleList: cs) { l, e in
                if l == nil {
                    lastErr = (e as NSError?)?.localizedDescription ?? "невідомо"
                    store?.removeContentRuleList(forIdentifier: "monix-cosmetic") { _ in finish(false) }
                } else { finish(true) }
            }
        }
        func attempt(_ i: Int) {
            guard i < attempts.count else { fail("WebKit не прийняв правила (net \(net.count), exc \(exc.count), cos \(cos.count)): " + lastErr); return }
            guard let d = try? JSONSerialization.data(withJSONObject: attempts[i]), let s = String(data: d, encoding: .utf8) else { return }
            store?.compileContentRuleList(forIdentifier: "monix-filters", encodedContentRuleList: s) { l, e in
                if l == nil { lastErr = (e as NSError?)?.localizedDescription ?? "невідомо"; attempt(i + 1) }
                else { compileCosmetic(attempts[i].count, i + 1) }
            }
        }
        attempt(0)
    }
}
