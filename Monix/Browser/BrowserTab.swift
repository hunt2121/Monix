import SwiftUI
import WebKit
import Combine

final class BrowserTab: NSObject, ObservableObject, Identifiable, WKNavigationDelegate, WKUIDelegate {
    let id = UUID()
    @Published var title = ""
    @Published var url: URL?
    @Published var isLoading = false
    @Published var progress: Double = 0
    @Published var canGoBack = false
    @Published var canGoForward = false
    @Published var thumbnail: UIImage?
    /// Колір сторінки зверху (theme-color або фон сторінки): панель браузера бере його, як Safari.
    @Published var pageColor: UIColor?
    var onNewTab: ((URLRequest) -> Void)?
    var onCommit: ((BrowserTab) -> Void)?
    var onFullscreen: ((Bool) -> Void)?
    /// Розмір області сторінки на моніторі: щоб сторінка з першого кадру верстала десктоп, а не мобільну версію.
    var initialSize = CGSize(width: 1920, height: 994)
    /// Фіксований розмір екрана (роздільність монітора), який бачать сайти.
    var screenSize = CGSize(width: 1920, height: 1080)

    /// Рідний повний екран WebKit замість імітації (WebScript.fullscreen). Спробували 14.12 (збірка 37): відхилено автором (немає курсора поверх нього, не редагується). Тому false.
    static let nativeFullscreen = false
    /// Під час повного екрана панелі застосунку (верхня панель, вкладки, бокова) ховаються. false = тест без зміни розміру вебвʼю.
    static let hidePanelsInFullscreen = true
    /// Сторінка лежить під скляними панелями (вʼюпорт зі зсувом). false: сторінка починається під панелями, як було.
    static let pageUnderBars = true

    private static func install(on c: WKUserContentController, screen: CGSize) {
        c.removeAllUserScripts()
        c.addUserScript(WKUserScript(source: WebScript.screenSetup(screen), injectionTime: .atDocumentStart, forMainFrameOnly: false))
        c.addUserScript(WKUserScript(source: WebScript.videoProbe, injectionTime: .atDocumentStart, forMainFrameOnly: false))
        c.addUserScript(WKUserScript(source: WebScript.source, injectionTime: .atDocumentStart, forMainFrameOnly: false))
        c.addUserScript(WKUserScript(source: WebScript.macSpoof, injectionTime: .atDocumentStart, forMainFrameOnly: false))
        c.addUserScript(WKUserScript(source: AdBlock.scriptlets, injectionTime: .atDocumentStart, forMainFrameOnly: false))
        c.addUserScript(WKUserScript(source: AdBlock.youtube, injectionTime: .atDocumentStart, forMainFrameOnly: false))
        c.addUserScript(WKUserScript(source: WebScript.collapse, injectionTime: .atDocumentStart, forMainFrameOnly: false))
        if !nativeFullscreen { c.addUserScript(WKUserScript(source: WebScript.fullscreen, injectionTime: .atDocumentStart, forMainFrameOnly: false)) }
    }

    /// Нова роздільність: оновити розмір екрана для сайтів (діє для поточної сторінки та наступних).
    func applyScreen(_ size: CGSize) {
        screenSize = size
        initialSize = CGSize(width: size.width, height: size.height - 86)
        Self.install(on: webView.configuration.userContentController, screen: size)
        webView.evaluateJavaScript(WebScript.screenSetup(size), completionHandler: nil)
    }

    lazy var webView: WKWebView = {
        let cfg = WKWebViewConfiguration()
        cfg.allowsInlineMediaPlayback = true
        if Self.nativeFullscreen { cfg.preferences.isElementFullscreenEnabled = true }
        cfg.mediaTypesRequiringUserActionForPlayback = []
        cfg.allowsPictureInPictureMediaPlayback = true
        cfg.defaultWebpagePreferences.preferredContentMode = .desktop
        Self.install(on: cfg.userContentController, screen: screenSize)
        AdBlock.attach(to: cfg.userContentController)
        cfg.userContentController.add(FullscreenHandler { [weak self] on in self?.onFullscreen?(on); if !on { self?.revive() } else { DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { self?.dumpLayers("на вході, через 0,6 с") } } }, name: "mxfs")
        cfg.userContentController.add(ReportHandler { AppModel.shared.fsReport = $0 }, name: "mxdbg")
        cfg.userContentController.add(ReportHandler { AppModel.shared.noteVideo($0) }, name: "mxvid")
        cfg.userContentController.add(ReportHandler { AppModel.shared.noteVideoDump($0) }, name: "mxvdiag")
        cfg.userContentController.add(FocusHandler { AppModel.shared.fieldFocus($0) }, name: "mxfocus")
        let w = WKWebView(frame: CGRect(origin: .zero, size: initialSize), configuration: cfg)
        w.customUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.1 Safari/605.1.15"
        w.navigationDelegate = self
        w.uiDelegate = self
        w.allowsBackForwardNavigationGestures = false
        w.isOpaque = true
        w.scrollView.isScrollEnabled = false   // прокрутка — лише курсором
        w.scrollView.bounces = false
        w.scrollView.minimumZoomScale = 1; w.scrollView.maximumZoomScale = 1; w.scrollView.pinchGestureRecognizer?.isEnabled = false
        bind(w)
        return w
    }()

    private var bag = Set<AnyCancellable>()
    private func bind(_ w: WKWebView) {
        w.publisher(for: \.url).receive(on: DispatchQueue.main).sink { [weak self] in self?.url = $0 }.store(in: &bag)
        w.publisher(for: \.title).receive(on: DispatchQueue.main).sink { [weak self] in self?.title = $0 ?? "" }.store(in: &bag)
        w.publisher(for: \.estimatedProgress).receive(on: DispatchQueue.main).sink { [weak self] in self?.progress = $0 }.store(in: &bag)
        if #available(iOS 15.0, *) {
            w.publisher(for: \.themeColor).receive(on: DispatchQueue.main).sink { [weak self] _ in self?.updatePageColor() }.store(in: &bag)
            w.publisher(for: \.underPageBackgroundColor).receive(on: DispatchQueue.main).sink { [weak self] _ in self?.updatePageColor() }.store(in: &bag)
        }
        w.publisher(for: \.isLoading).receive(on: DispatchQueue.main).sink { [weak self] in self?.isLoading = $0 }.store(in: &bag)
        w.publisher(for: \.canGoBack).receive(on: DispatchQueue.main).sink { [weak self] in self?.canGoBack = $0 }.store(in: &bag)
        w.publisher(for: \.canGoForward).receive(on: DispatchQueue.main).sink { [weak self] in self?.canGoForward = $0 }.store(in: &bag)
    }

    private func updatePageColor() {
        guard #available(iOS 15.0, *) else { return }
        var c = webView.themeColor ?? webView.underPageBackgroundColor
        var a: CGFloat = 0
        if let cc = c, !cc.getRed(nil, green: nil, blue: nil, alpha: &a) || a < 0.5 { c = nil }
        // Лише при справжній зміні: інакше оновлення вʼюпорта ↔ колір сторінки ходять по колу й зависають програму.
        if let n = c, let o = pageColor, n.isEqual(o) { return }
        if c == nil && pageColor == nil { return }
        pageColor = c
    }
    /// Колір панелі: колір сторінки або майже білий із відтінком (як світла панель Safari).
    var barTint: Color { Color(pageColor ?? UIColor(red: 250 / 255, green: 249 / 255, blue: 252 / 255, alpha: 1)) }
    var barDark: Bool {
        guard let c = pageColor else { return false }
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard c.getRed(&r, green: &g, blue: &b, alpha: &a) else { return false }
        return 0.299 * r + 0.587 * g + 0.114 * b < 0.5
    }

    var isStart: Bool { url == nil && !isLoading }
    var host: String {
        guard let h = url?.host else { return "" }
        return h.hasPrefix("www.") ? String(h.dropFirst(4)) : h
    }
    var displayTitle: String { title.isEmpty ? (host.isEmpty ? "Початкова сторінка" : host) : title }

    func load(_ u: URL) { webView.load(URLRequest(url: u)) }
    /// Лише діагностика: після виходу з повного екрана записуємо дерево шарів. Жодних «підштовхувань» вебвʼю (вони лише моргали й не допомагали).
    func revive() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in self?.dumpLayers("через 0,2 с після виходу") }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in self?.dumpLayers("через 1 с після виходу") }
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) { [weak self] in self?.dumpLayers("через 4 с після виходу") }
    }
    /// Дерево шарів вебвʼю для діагностики білого поля після виходу з повного екрана.
    func dumpLayers(_ tag: String) {
        let w = webView
        var lines: [String] = ["ШАРИ \(tag): вебвʼю \(Int(w.frame.width))x\(Int(w.frame.height)) hidden=\(w.isHidden) alpha=\(w.alpha) вікно=\(w.window != nil)"]
        func walk(_ l: CALayer, _ d: Int) {
            guard lines.count < 60, d < 9 else { return }
            let f = l.frame
            lines.append(String(repeating: "  ", count: d) + "\(type(of: l)) [\(Int(f.minX)),\(Int(f.minY)) \(Int(f.width))x\(Int(f.height))]" + (l.isHidden ? " hidden" : "") + (l.opacity < 1 ? " op=\(l.opacity)" : "") + (l.contents != nil ? " contents" : "") + (l.masksToBounds ? " clip" : ""))
            l.sublayers?.forEach { walk($0, d + 1) }
        }
        walk(w.layer, 0)
        lines.append("— UIView-дерево:")
        func vw(_ v: UIView, _ d: Int) {
            guard lines.count < 110, d < 6 else { return }
            let f = v.frame
            lines.append(String(repeating: "  ", count: d) + "\(type(of: v)) [\(Int(f.minX)),\(Int(f.minY)) \(Int(f.width))x\(Int(f.height))]" + (v.isHidden ? " hidden" : "") + (v.alpha < 1 ? " a=\(v.alpha)" : "") + (v.clipsToBounds ? " clip" : ""))
            v.subviews.forEach { vw($0, d + 1) }
        }
        vw(w, 0)
        AppModel.shared.noteVideoDump(lines.joined(separator: "\n"))
    }
    func exitFullscreen() {
        if Self.nativeFullscreen { webView.closeAllMediaPresentations(completionHandler: {}) }
        webView.evaluateJavaScript("window.__monixFsExit && window.__monixFsExit()", completionHandler: nil)
    }
    func goBack() { if canGoBack { webView.goBack() } else if url != nil { webView.stopLoading(); url = nil; title = "" } }
    func goForward() { if canGoForward { webView.goForward() } }
    func reload() { if url != nil { webView.reload() } }

    func snapshot(size: CGSize) {
        guard url != nil, webView.window != nil || webView.superview != nil else { return }
        let cfg = WKSnapshotConfiguration()
        cfg.snapshotWidth = 480
        webView.takeSnapshot(with: cfg) { [weak self] img, _ in DispatchQueue.main.async { if let img { self?.thumbnail = img } } }
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) { onFullscreen?(false) }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { onCommit?(self); snapshot(size: .zero) }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        onNewTab?(navigationAction.request)
        return nil
    }
}

/// Окремий обробник, щоб WKUserContentController не тримав вкладку сильним посиланням.
final class FullscreenHandler: NSObject, WKScriptMessageHandler {
    let f: (Bool) -> Void
    init(_ f: @escaping (Bool) -> Void) { self.f = f }
    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
        DispatchQueue.main.async { self.f((m.body as? Bool) ?? false) }
    }
}

final class ReportHandler: NSObject, WKScriptMessageHandler {
    let f: (String) -> Void
    init(_ f: @escaping (String) -> Void) { self.f = f }
    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
        if let t = m.body as? String { DispatchQueue.main.async { self.f(t) } }
    }
}

/// Повідомлення зі сторінки: поле вводу отримало (true) чи втратило (false) фокус.
final class FocusHandler: NSObject, WKScriptMessageHandler {
    private let on: (Bool) -> Void
    init(_ on: @escaping (Bool) -> Void) { self.on = on }
    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
        let v = (m.body as? Int) == 1
        DispatchQueue.main.async { self.on(v) }
    }
}
