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
                            .onAppear { AppModel.shared.externalConnected = true }
                            .onChange(of: g.size, initial: true) { _, n in AppModel.shared.externalInfo = "\(Int(n.width))×\(Int(n.height)) pt (iOS 27)" }
                            .onDisappear { AppModel.shared.externalConnected = false; AppModel.shared.externalInfo = "—" }
                    }
                }
            }
        } else {
            content
        }
    }
}
