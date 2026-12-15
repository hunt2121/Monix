import SwiftUI

/// Зовнішній екран. До iOS 27 сцену для нього створює система за записом у Info.plist (ExternalSceneDelegate).
/// З iOS 27 цю сцену віддають лише аксесуару сцени: показуємо в ньому той самий монітор.
struct ExternalMonitorModifier: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 27.0, *) {
            content.sceneAccessory {
                ExternalNonInteractiveAccessory {
                    GeometryReader { g in
                        MonitorRoot().modifier(AppEnvironment())
                            .onAppear { AppModel.shared.externalConnected = true; ExternalProbe.snapshot("підключення") }
                            .onChange(of: g.size, initial: true) { _, n in
                                AppModel.shared.externalInfo = "\(Int(n.width))×\(Int(n.height)) pt (iOS 27)"
                                let i = g.safeAreaInsets
                                AppModel.shared.logExternal("розмір \(Int(n.width))×\(Int(n.height)), відступи безпечної зони L\(Int(i.leading)) T\(Int(i.top)) R\(Int(i.trailing)) B\(Int(i.bottom)), вибрано \(AppModel.shared.settings.resolution.rawValue)")
                            }
                            .onDisappear { AppModel.shared.externalConnected = false; AppModel.shared.externalInfo = "—" }
                    }
                    // Підгонка під сцену: на весь розмір, відступи безпечної зони не зменшують картинку.
                    .ignoresSafeArea()
                }
            }
        } else {
            content
        }
    }
}

/// Діагностика монітора: що бачить система в різні моменти (підключення, згортання, розгортання).
enum ExternalProbe {
    static func snapshot(_ why: String) {
        guard Diag.on else { return }
        var parts: [String] = []
        for sc in UIApplication.shared.connectedScenes {
            guard let ws = sc as? UIWindowScene else { continue }
            let s = ws.screen
            let role = ws.session.role.rawValue.replacingOccurrences(of: "UIWindowSceneSessionRole", with: "")
            let wins = ws.windows.map { "\(Int($0.bounds.width))×\(Int($0.bounds.height)) safe \(Int($0.safeAreaInsets.left))/\(Int($0.safeAreaInsets.top))/\(Int($0.safeAreaInsets.right))/\(Int($0.safeAreaInsets.bottom))" }.joined(separator: ",")
            parts.append("\(role): екран \(Int(s.bounds.width))×\(Int(s.bounds.height)) нативно \(Int(s.nativeBounds.width))×\(Int(s.nativeBounds.height)) масштаб \(s.scale) \(s === UIScreen.main ? "основний" : "зовнішній"), вікна [\(wins)]")
        }
        AppModel.shared.logExternal("\(why): " + (parts.isEmpty ? "сцен немає" : parts.joined(separator: " | ")))
    }
}
