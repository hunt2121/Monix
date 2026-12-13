import GameController
import UIKit

/// Підтримка фізичної миші (GCMouse). Клавіатура обробляється в KeyCaptureView.
final class HardwareInput {
    private weak var model: AppModel?

    func start(_ m: AppModel) {
        model = m
        NotificationCenter.default.addObserver(forName: .GCMouseDidConnect, object: nil, queue: .main) { [weak self] n in
            if let mouse = n.object as? GCMouse { self?.attach(mouse) }
        }
        GCMouse.mice().forEach(attach)
    }

    private func attach(_ mouse: GCMouse) {
        guard let input = mouse.mouseInput else { return }
        input.mouseMovedHandler = { [weak self] _, dx, dy in
            self?.model?.cursor.move(dx: CGFloat(dx), dy: CGFloat(-dy))
        }
        input.leftButton.pressedChangedHandler = { [weak self] _, _, pressed in
            guard let m = self?.model else { return }
            if !pressed { m.monitor.click(at: m.cursor.pos, button: 0) }
        }
        input.rightButton?.pressedChangedHandler = { [weak self] _, _, pressed in
            guard pressed, let m = self?.model else { return }
            m.monitor.click(at: m.cursor.pos, button: 2)
        }
        input.scroll.valueChangedHandler = { [weak self] _, x, y in
            guard let m = self?.model else { return }
            m.monitor.scroll(at: m.cursor.pos, dx: CGFloat(x) * 12, dy: CGFloat(-y) * 12)
        }
    }
}
