import SwiftUI
import UIKit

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

    func toggleKeyboard() { keyboardOn.toggle() }
    func toggleMod(_ m: Modifier) { if mods.contains(m) { mods.remove(m) } else { mods.insert(m) } }
}
