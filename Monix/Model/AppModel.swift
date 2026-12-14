import SwiftUI
import UIKit
import GameController

enum Route { case control, search, tabs, settings }
enum Modifier: Hashable { case ctrl, alt, cmd }

final class AppModel: ObservableObject {
    static let shared = AppModel()

    @Published var route: Route = .control
    @Published var keyboardOn = false
    /// Фізична клавіатура: перевірка на старті (GCKeyboard.coalesced), далі сповіщення про підключення/відключення й натискання її клавіші.
    var hardwareKeyboard = false
    private(set) var focusSignals = 0
    private(set) var lastFocusSignal = "—"
    @Published var mods: Set<Modifier> = []
    @Published var externalConnected = false
    @Published var externalInfo = "—"
    /// Звіт останнього повного екрана (розміри елемента й вікна) для налагодження.
    @Published private var fsRaw = "Ще не було: розгорніть відео на весь екран"
    /// Звіт повного екрана; зверху рядок про клавіатуру (стан GCKeyboard і наш прапорець) для налагодження автовідкриття.
    var fsReport: String {
        get { "Клавіатура: система \(GCKeyboard.coalesced == nil ? "не бачить фізичної" : "бачить фізичну"), прапорець \(hardwareKeyboard ? "так" : "ні"), сигналів поля: \(focusSignals), останній: \(lastFocusSignal)\n" + fsRaw }
        set { fsRaw = newValue }
    }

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
        hardwareKeyboard = GCKeyboard.coalesced != nil
        let nc = NotificationCenter.default
        nc.addObserver(forName: .GCKeyboardDidConnect, object: nil, queue: .main) { [weak self] _ in self?.hardwareKeyboard = true }
        nc.addObserver(forName: .GCKeyboardDidDisconnect, object: nil, queue: .main) { [weak self] _ in self?.hardwareKeyboard = false }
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
    /// Поле вводу в браузері отримало фокус: показати екранну клавіатуру якщо фізичної немає (див. hardwareKeyboard).
    func fieldFocus(_ on: Bool) {
        focusSignals += 1; lastFocusSignal = on ? "так" : "ні"; objectWillChange.send()
        if on {
            guard !hardwareKeyboard, !keyboardOn else { return }
            keyboardOn = true; autoKeyboard = true
        } else if autoKeyboard {
            keyboardOn = false; autoKeyboard = false
        }
    }
    func toggleMod(_ m: Modifier) { if mods.contains(m) { mods.remove(m) } else { mods.insert(m) } }
}
