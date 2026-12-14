import SwiftUI

final class CursorModel: ObservableObject {
    @Published var pos = CGPoint(x: 960, y: 540)
    /// Курсор ховається, якщо ним не користувались `idleSeconds` секунд; будь-яка дія повертає його.
    @Published var visible = true
    static let idleSeconds: Double = 3
    private var hideWork: DispatchWorkItem?
    private let settings: SettingsStore
    init(settings: SettingsStore) { self.settings = settings }

    var bounds: CGSize { settings.resolution.size }

    /// Рух пальця по трекпаду (pt) → зсув курсора з прискоренням.
    func move(dx: CGFloat, dy: CGFloat) {
        let len = hypot(dx, dy)
        let base = 0.7 + settings.cursorSpeed * 2.6
        let accel = 1 + min(len / 14, 1.6) * 0.6
        let k = CGFloat(base) * accel * (bounds.width / 1920)
        set(CGPoint(x: pos.x + dx * k, y: pos.y + dy * k))
    }

    func wake() {
        if !visible { visible = true }
        hideWork?.cancel()
        let w = DispatchWorkItem { [weak self] in self?.visible = false }
        hideWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.idleSeconds, execute: w)
    }

    func set(_ p: CGPoint) {
        wake()
        let b = bounds
        let np = CGPoint(x: min(max(p.x, 0), b.width - 1), y: min(max(p.y, 0), b.height - 1))
        pos = np
        AppModel.shared.monitor.hover(at: np)
    }
}
