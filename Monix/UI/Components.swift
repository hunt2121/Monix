import SwiftUI

struct StatusButton: View {
    var connected: Bool
    var body: some View {
        ProminentCapsule(color: connected ? Theme.blue : Theme.red, height: 44) {
            HStack(spacing: 6) {
                Image(systemName: "display").font(.system(size: 17, weight: .regular))
                Text(connected ? "Підключено" : "Відключено").font(.system(size: 17, weight: .semibold))
            }.foregroundStyle(.white)
        }
        .allowsHitTesting(false)
    }
}

/// Адресний рядок: назад · адреса (меню сторінки / адреса / оновити) · вкладки.
struct AddressRow: View {
    @EnvironmentObject var model: AppModel
    @ObservedObject var browser: BrowserStore
    var height: CGFloat = 48

    var body: some View {
        let tab = browser.current
        HStack(spacing: Theme.gap) {
            GlassCircleButton(size: height, action: { tab.goBack() }) {
                Image(systemName: "chevron.left").font(.system(size: 18, weight: .semibold)).foregroundStyle(.white)
            }
            HStack(spacing: 0) {
                Menu {
                    Button { if let u = tab.url { UIPasteboard.general.string = u.absoluteString } } label: { Label("Скопіювати посилання", systemImage: "link") }
                    Button { if let u = tab.url { model.favorites.add(name: tab.displayTitle, url: u.absoluteString) } } label: { Label("Додати у вибране", systemImage: "star") }
                    Button { if let u = tab.url { share(u) } } label: { Label("Поділитися", systemImage: "square.and.arrow.up") }
                } label: { PageMenuGlyph().frame(width: 52, height: height) }
                Button { model.route = .search } label: {
                    Text(tab.host.isEmpty ? "Пошук або адреса" : tab.host)
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(tab.host.isEmpty ? Theme.dim : .white)
                        .lineLimit(1).frame(maxWidth: .infinity)
                }.buttonStyle(.plain)
                Button { tab.reload() } label: {
                    Image(systemName: "arrow.clockwise").font(.system(size: 15, weight: .semibold)).foregroundStyle(.white).frame(width: 52, height: height)
                }.buttonStyle(.plain)
            }
            .frame(height: height).glass(in: Capsule())
            GlassCircleButton(size: height, action: { prepareTabs() }) { TabsGlyph(color: .white) }
        }
        .frame(height: height)
    }

    private func prepareTabs() { browser.current.snapshot(size: .zero); model.route = .tabs }
    private func share(_ u: URL) {
        let vc = UIActivityViewController(activityItems: [u], applicationActivities: nil)
        UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first?.rootViewController?.present(vc, animated: true)
    }
}

struct BottomBar: View {
    @EnvironmentObject var model: AppModel
    var height: CGFloat = 62

    var body: some View {
        HStack(spacing: 0) {
            item("keyboard", selected: model.keyboardOn) { model.toggleKeyboard() }
            item("doc.on.clipboard") { model.monitor.paste() }
            item("star") { model.browser.goHome() }
            item("plus") { model.browser.newTab() }
            item("gearshape") { model.route = .settings }
        }
        .frame(height: height)
    }

    private func item(_ symbol: String, selected: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZStack {
                if selected { Capsule().fill(Theme.raised).frame(height: min(height, 54) - 6).padding(.horizontal, 6) }
                Image(systemName: symbol).font(.system(size: 20, weight: .regular)).foregroundStyle(.white)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}

/// Ряд клавіш над клавіатурою: esc tab ⌃ ⌥ ⌘ ← ↑ ↓ → і сховати клавіатуру.
struct ModifierRow: View {
    @EnvironmentObject var model: AppModel
    var body: some View {
        HStack(spacing: 4) {
            key("esc") { model.monitor.key("Escape") }
            key("tab") { model.monitor.key("Tab") }
            mod("⌃", .ctrl); mod("⌥", .alt); mod("⌘", .cmd)
            key("←") { model.monitor.key("ArrowLeft") }
            key("↑") { model.monitor.key("ArrowUp") }
            key("↓") { model.monitor.key("ArrowDown") }
            key("→") { model.monitor.key("ArrowRight") }
            Button { model.keyboardOn = false } label: {
                Image(systemName: "keyboard.chevron.compact.down").font(.system(size: 14)).foregroundStyle(.white)
                    .frame(maxWidth: .infinity).frame(height: 44).background(Theme.raised, in: RoundedRectangle(cornerRadius: 8))
            }.buttonStyle(.plain)
        }
        .padding(.horizontal, 6)
    }

    private func key(_ t: String, _ a: @escaping () -> Void) -> some View {
        Button(action: a) {
            Text(t).font(.system(size: 12, weight: .semibold)).foregroundStyle(.white)
                .frame(maxWidth: .infinity).frame(height: 44).background(Theme.raised, in: RoundedRectangle(cornerRadius: 8))
        }.buttonStyle(.plain)
    }
    private func mod(_ t: String, _ m: Modifier) -> some View {
        let on = model.mods.contains(m)
        return Button { model.toggleMod(m) } label: {
            Text(t).font(.system(size: 12, weight: .semibold)).foregroundStyle(.white)
                .frame(maxWidth: .infinity).frame(height: 44).background(on ? Theme.blue : Theme.raised, in: RoundedRectangle(cornerRadius: 8))
        }.buttonStyle(.plain)
    }
}
