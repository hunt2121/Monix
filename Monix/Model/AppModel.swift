import SwiftUI
import UIKit
import GameController

enum Route { case control, search, tabs, settings }
enum Modifier: Hashable { case ctrl, alt, cmd }

final class AppModel: ObservableObject {
    static let shared = AppModel()

    @Published var route: Route = .control
    @Published var keyboardOn = false
    /// Фізична клавіатура: лише за справжнім натисканням її клавіші (KeyCaptureView); скидається при відключенні. GCKeyboard.coalesced і DidConnect без клавіатури хибно «бачать» її (автор, 14.12), тому не використовуються.
    var hardwareKeyboard = false
    private(set) var focusSignals = 0
    private(set) var lastFocusSignal = "—"
    /// Останні джерела відео зі сторінок (діагностика): пряме посилання чи blob.
    private var videoLog: [String] = []
    func noteVideo(_ t: String) {
        videoLog.append(t); if videoLog.count > 5 { videoLog.removeFirst() }
        objectWillChange.send()
    }
    /// Докладні знімки стану відео (вхід/вихід з повного екрана), до ~16000 знаків; новіші в кінці.
    private var videoDump = ""
    func noteVideoDump(_ t: String) {
        videoDump += (videoDump.isEmpty ? "" : "\n\n") + t
        if videoDump.count > 16000 { videoDump = String(videoDump.suffix(16000)) }
        objectWillChange.send()
    }
    func clearVideoDump() { videoDump = ""; objectWillChange.send() }
    @Published var mods: Set<Modifier> = []
    @Published var externalConnected = false
    @Published var externalInfo = "—"
    /// Журнал розмірів зовнішнього екрана (для діагностики: коли й чому розмір міняється між 1920×1080 і 1728×1080).
    @Published var externalLog: [String] = []
    func logExternal(_ t: String) {
        guard Diag.on else { return }
        let f = DateFormatter(); f.dateFormat = "HH:mm:ss"
        externalLog.append(f.string(from: Date()) + " " + t)
        if externalLog.count > 30 { externalLog.removeFirst() }
    }
    /// Текст, який набирають у пошуку на iPhone: показується в рядку адреси на моніторі.
    @Published var searchText = ""
    /// Звіт останнього повного екрана (розміри елемента й вікна) для налагодження.
    @Published private var fsRaw = "Ще не було: розгорніть відео на весь екран"
    /// Звіт повного екрана; зверху рядок про клавіатуру (стан GCKeyboard і наш прапорець) для налагодження автовідкриття.
    var fsReport: String {
        get { (Diag.on ? MemoryDiag.report(tabs: browser.tabs.count, thumbBytes: browser.tabs.reduce(0) { $0 + ($1.thumbData?.count ?? 0) }) + "\n" : "") + "Клавіатура: система \(GCKeyboard.coalesced == nil ? "не бачить фізичної" : "бачить фізичну"), прапорець \(hardwareKeyboard ? "так" : "ні"), сигналів поля: \(focusSignals), останній: \(lastFocusSignal)\n" + AdBlock.status + "\n" + (externalLog.isEmpty ? "Монітор: ще не було" : "Монітор:\n" + externalLog.joined(separator: "\n")) + "\n" + (videoLog.isEmpty ? "Відео: ще не було" : "Відео:\n" + videoLog.joined(separator: "\n")) + (videoDump.isEmpty ? "" : "\n\n" + videoDump) + "\n\n" + fsRaw }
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
        let nc = NotificationCenter.default
        nc.addObserver(forName: .GCKeyboardDidDisconnect, object: nil, queue: .main) { [weak self] _ in self?.hardwareKeyboard = false }
        BackgroundAudio.shared.setEnabled(settings.backgroundPlayback)
        for (n, why) in [(UIApplication.willEnterForegroundNotification, "розгортання"), (UIApplication.didBecomeActiveNotification, "активний"), (UIApplication.didEnterBackgroundNotification, "згортання")] {
            nc.addObserver(forName: n, object: nil, queue: .main) { _ in
                ExternalProbe.snapshot(why)
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { ExternalProbe.snapshot(why + " +1.5 с") }
            }
        }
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
}
