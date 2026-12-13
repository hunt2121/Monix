import SwiftUI

@main
struct MonixApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate

    var body: some Scene {
        WindowGroup {
            RootView()
                .modifier(AppEnvironment())
                .preferredColorScheme(.dark)
        }
    }
}

struct AppEnvironment: ViewModifier {
    func body(content: Content) -> some View {
        let m = AppModel.shared
        content
            .environmentObject(m).environmentObject(m.settings).environmentObject(m.favorites)
            .environmentObject(m.browser).environmentObject(m.cursor)
    }
}

struct RootView: View {
    @EnvironmentObject var model: AppModel
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            switch model.route {
            case .control: ControlScreen()
            case .search: SearchScreen()
            case .tabs: TabsScreen()
            case .settings: SettingsScreen()
            }
        }
        .animation(.easeInOut(duration: 0.2), value: model.route)
        .animation(.easeInOut(duration: 0.2), value: model.keyboardOn)
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        AppModel.shared.start()
        return true
    }

    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        if connectingSceneSession.role == .windowExternalDisplayNonInteractive {
            let c = UISceneConfiguration(name: "External", sessionRole: connectingSceneSession.role)
            c.sceneClass = UIWindowScene.self
            c.delegateClass = ExternalSceneDelegate.self
            return c
        }
        return UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
    }
}

@objc(ExternalSceneDelegate)
final class ExternalSceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let ws = scene as? UIWindowScene else { return }
        let w = UIWindow(windowScene: ws)
        let host = UIHostingController(rootView: MonitorRoot().modifier(AppEnvironment()))
        host.view.backgroundColor = .black
        w.rootViewController = host
        w.isHidden = false
        window = w
        AppModel.shared.externalDidConnect(ws.screen)
    }

    func sceneDidDisconnect(_ scene: UIScene) { AppModel.shared.externalDidDisconnect() }
}
