import SwiftUI

@main
struct MonixApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate

    var body: some Scene {
        WindowGroup {
            RootView()
                .modifier(AppEnvironment())
                .preferredColorScheme(.dark)
                .modifier(ExternalMonitorModifier())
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
        // Після повернення з фону система інколи лишає «порожню» клавіатуру: розкладка стискалась до верхньої половини.
        // Рахуємо клавіатуру в розкладці лише коли екранна клавіатура справді ввімкнена.
        .ignoresSafeArea(model.keyboardOn ? [] : .keyboard, edges: .bottom)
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
        // Без ручного розміру: вікно з UIWindow(windowScene:) саме бере межі сцени (для AirPlay вони можуть з'явитись пізніше).
        let w = UIWindow(windowScene: ws)
        w.backgroundColor = .black
        let host = UIHostingController(rootView: MonitorRoot().modifier(AppEnvironment()))
        host.view.backgroundColor = .black
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        w.rootViewController = host
        w.isHidden = false
        window = w
        AppModel.shared.externalDidConnect(ws.screen)
        // AirPlay встановлює режим екрана з затримкою: підганяємо вікно ще кілька разів.
        for d in [0.3, 1.0, 2.5] { DispatchQueue.main.asyncAfter(deadline: .now() + d) { [weak self, weak ws] in if let ws { self?.refit(ws) } } }
        NotificationCenter.default.addObserver(forName: UIScreen.modeDidChangeNotification, object: ws.screen, queue: .main) { [weak self, weak ws] _ in
            if let ws { self?.refit(ws) }
        }
    }

    /// Режим екрана на першому підключенні встановлюється вже після створення сцени: підганяємо вікно під нові межі.
    func windowScene(_ windowScene: UIWindowScene, didUpdate previousCoordinateSpace: UICoordinateSpace, interfaceOrientation previousInterfaceOrientation: UIInterfaceOrientation, traitCollection previousTraitCollection: UITraitCollection) {
        refit(windowScene)
    }

    private func refit(_ ws: UIWindowScene) {
        // AirPlay: на підключенні межі екрана можуть бути нульовими (розмір приходить пізніше) — тоді беремо межі сцени.
        var b = ws.screen.bounds
        if b.width < 10 || b.height < 10 { b = ws.coordinateSpace.bounds }
        guard b.width >= 10, b.height >= 10 else { return }
        window?.frame = b
        window?.rootViewController?.view.frame = b
        window?.rootViewController?.view.setNeedsLayout()
        window?.rootViewController?.view.layoutIfNeeded()
        window?.isHidden = false
        AppModel.shared.externalDidConnect(ws.screen)
    }

    func sceneDidBecomeActive(_ scene: UIScene) { if let ws = scene as? UIWindowScene { refit(ws) } }
    func sceneWillEnterForeground(_ scene: UIScene) { if let ws = scene as? UIWindowScene { refit(ws) } }

    func sceneDidDisconnect(_ scene: UIScene) { AppModel.shared.externalDidDisconnect() }
}
