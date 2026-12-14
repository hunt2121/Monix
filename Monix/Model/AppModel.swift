import SwiftUI
import UIKit
import GameController

enum Route { case control, search, tabs, settings }
enum Modifier: Hashable { case ctrl, alt, cmd }

final class AppModel: ObservableObject {
    static let shared = AppModel()

    @Published var route: Route = .control
    @Published var keyboardOn = false
    @Published var mods: Set<Modifier> = []
    @Published var externalConnected = false
    @Published var externalInfo = "—"
    /// Звіт останнього повного екрана (розміри елемента й вікна) для налагодження.
    @Published var fsReport = "Ще не було: розгорніть відео на весь екран"

    let settings = SettingsStore()
    let favorites = FavoritesStore()
    let browser: BrowserStore
    let cursor: CursorModel
    let monitor = MonitorController()
    let hardware = HardwareInput()

    private init() {
        browser = BrowserStore(settings: settings, favorites: favorites)
        cursor = CursorModel(settings: settings)
    }

    func start() {
        monitor.model = self
        hardware.start(self)
        BackgroundAudio.shared.setEnabled(settings.backgroundPlayback)
    }

    func externalDidConnect(_ screen: UIScreen) {
        externalConnected = true
        let b = screen.nativeBounds
        let hz = max(screen.maximumFramesPerSecond, 60)
        externalInfo = "\(Int(b.width))×\(Int(b.height)) · \(hz) Гц"
    }

    func externalDidDisconnect() {
        externalConnected = false
        externalInfo = "—"
    }

    /// Клавіатуру відкрито автоматично через поле вводу (її ж і ховаємо, коли фокус зник).
    private var autoKeyboard = false
    func toggleKeyboard() { autoKeyboard = false; keyboardOn.toggle() }
    /// Поле вводу в браузері отримало фокус: показати екранну клавіатуру (перевірку на фізичну прибрано: автор без периферії, а GCKeyboard міг хибно показувати клавіатуру).
    func fieldFocus(_ on: Bool) {
        if on {
            guard !keyboardOn else { return }
            keyboardOn = true; autoKeyboard = true
        } else if autoKeyboard {
            keyboardOn = false; autoKeyboard = false
        }
    }
    func toggleMod(_ m: Modifier) { if mods.contains(m) { mods.remove(m) } else { mods.insert(m) } }
}
