import SwiftUI
import WebKit

struct HitRegion {
    var frame: CGRect
    var z: Int
    var action: () -> Void
    var secondary: (() -> Void)? = nil
}

/// Зв'язує курсор з трекпада з елементами браузера на моніторі та сторінкою всередині.
final class MonitorController: ObservableObject {
    weak var model: AppModel?
    private(set) var regions: [String: HitRegion] = [:]
    private var lastHoverTime: CFTimeInterval = 0
    private var lastSent = CGPoint(x: -1, y: -1)
    @Published var hoverID: String?

    func register(_ id: String, frame: CGRect, z: Int, action: @escaping () -> Void, secondary: (() -> Void)? = nil) {
        regions[id] = HitRegion(frame: frame, z: z, action: action, secondary: secondary)
    }
    func unregister(_ id: String) { regions[id] = nil }

    private func hit(at p: CGPoint) -> (String, HitRegion)? {
        // без проміжних масивів: викликається на кожен рух пальця
        var best: (String, HitRegion)?
        for (k, v) in regions where k != "content" && v.frame.contains(p) {
            if best == nil || v.z > best!.1.z { best = (k, v) }
        }
        return best
    }

    private var contentFrame: CGRect? { regions["content"]?.frame }
    private var web: WKWebView? {
        guard let m = model, !m.browser.current.isStart, m.route != .tabs else { return nil }
        return m.browser.current.webView
    }
    private func local(_ p: CGPoint) -> CGPoint? {
        guard let f = contentFrame, f.contains(p) else { return nil }
        return CGPoint(x: p.x - f.minX, y: p.y - f.minY)
    }

    private func js(_ code: String) { web?.evaluateJavaScript(code, completionHandler: nil) }

    // MARK: курсор
    func hover(at p: CGPoint) {
        let h = hit(at: p)?.0
        if h != hoverID { hoverID = h }
        guard web != nil, let l = local(p) else { return }
        let now = CACurrentMediaTime()
        if now - lastHoverTime < 0.03 { return }
        let q = CGPoint(x: CGFloat(Int(l.x)), y: CGFloat(Int(l.y)))
        if q == lastSent { return }   // той самий піксель: сторінці нема чого повторювати
        lastHoverTime = now; lastSent = q
        js("__monix.move(\(Int(l.x)),\(Int(l.y)))")
    }

    func click(at p: CGPoint, button: Int = 0) {
        model?.cursor.wake()
        if let (_, r) = hit(at: p) {
            if button == 0 { r.action() } else if button == 2 { r.secondary?() }
            return
        }
        if button == 2, let l = local(p), let w = web {
            w.evaluateJavaScript("__monix.ctx(\(Int(l.x)),\(Int(l.y)))") { [weak self] r, _ in
                guard let str = r as? String, let d = str.data(using: .utf8),
                      let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { return }
                DispatchQueue.main.async {
                    self?.model?.browser.pageMenu = PageMenuInfo(pos: p, link: o["link"] as? String ?? "", img: o["img"] as? String ?? "",
                                                                 sel: o["sel"] as? String ?? "", edit: o["edit"] as? Bool ?? false)
                }
            }
            return
        }
        if let l = local(p) { js("__monix.click(\(Int(l.x)),\(Int(l.y)),\(button))") }
    }

    func mouseDown(at p: CGPoint) {
        model?.cursor.wake()
        if hit(at: p) != nil { return }
        if let l = local(p) { js("__monix.mousedown(\(Int(l.x)),\(Int(l.y)))") }
    }
    func mouseUp(at p: CGPoint) {
        if let l = local(p) { js("__monix.mouseup(\(Int(l.x)),\(Int(l.y)))") }
    }

    func scroll(at p: CGPoint, dx: CGFloat, dy: CGFloat) {
        model?.cursor.wake()
        guard let m = model, let l = local(p) else { return }
        let s = CGFloat(0.8 + m.settings.scrollSpeed * 3.2) * (m.settings.reverseScroll ? -1 : 1)
        js("__monix.scroll(\(Int(l.x)),\(Int(l.y)),\(Double(-dx * s)),\(Double(-dy * s)))")
    }

    // MARK: клавіатура
    func type(_ text: String) {
        guard let m = model else { return }
        if m.favorites.draft != nil { m.favorites.input(text); return }
        if !m.mods.isEmpty {
            shortcut(text.lowercased(), mods: m.mods)
            m.mods = []
            return
        }
        let esc = text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "'", with: "\\'").replacingOccurrences(of: "\n", with: "\\n")
        js("__monix.type('\(esc)')")
    }

    func key(_ name: String) {
        guard let m = model else { return }
        if m.favorites.draft != nil {
            let f = m.favorites
            switch name {
            case "Backspace": f.backspace()
            case "Tab": f.field = (f.field + 1) % 3
            case "Escape": f.cancelEdit()
            case "Enter": if f.field < 2 { f.field += 1 } else { f.applyEdit() }
            default: break
            }
            return
        }
        if m.browser.fullscreen, name == "Escape" { m.browser.current.exitFullscreen(); return }
        let mods = m.mods
        let flags = "{ctrl:\(mods.contains(.ctrl)),alt:\(mods.contains(.alt)),meta:\(mods.contains(.cmd)),shift:false}"
        js("__monix.key('\(name)',\(flags))")
        if !mods.isEmpty { m.mods = [] }
    }

    func copySelection(cut: Bool = false) {
        web?.evaluateJavaScript("__monix.selection()") { [weak self] r, _ in
            if let s = r as? String, !s.isEmpty { UIPasteboard.general.string = s; if cut { self?.js("__monix.deleteSel()") } }
        }
    }
    func selectAll() { js("__monix.selectAll()") }

    func paste() {
        guard let s = UIPasteboard.general.string else { return }
        if let f = model?.favorites, f.draft != nil { f.input(s.replacingOccurrences(of: "\n", with: " ")); return }
        let esc = s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "'", with: "\\'").replacingOccurrences(of: "\n", with: "\\n")
        js("__monix.paste('\(esc)')")
    }

    func shortcut(_ k: String, mods: Set<Modifier>) {
        guard let m = model else { return }
        if mods.contains(.cmd) {
            switch k {
            case "a": js("__monix.selectAll()")
            case "c": web?.evaluateJavaScript("__monix.selection()") { r, _ in if let s = r as? String { UIPasteboard.general.string = s } }
            case "x":
                web?.evaluateJavaScript("__monix.selection()") { [weak self] r, _ in
                    if let s = r as? String { UIPasteboard.general.string = s; self?.js("__monix.deleteSel()") }
                }
            case "v": paste()
            case "z": js("__monix.undo()")
            case "l": m.route = .search
            case "t": m.browser.newTab()
            case "w": m.browser.close(m.browser.current.id)
            case "r": m.browser.current.reload()
            case "[": m.browser.current.goBack()
            case "]": m.browser.current.goForward()
            default: break
            }
        } else {
            js("__monix.key('\(k)',{ctrl:\(mods.contains(.ctrl)),alt:\(mods.contains(.alt)),meta:false,shift:false})")
        }
    }
}
