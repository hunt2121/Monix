import SwiftUI

struct StatusButton: View {
    var connected: Bool
    var body: some View {
        ProminentCapsule(color: connected ? Theme.blue : Theme.card, height: 44) {
            HStack(spacing: 11.44) {
                // Ширина значка = лише фарба (24·u), порожні поля всередині 40·u прибрано: блок по центру кнопки.
                SFGlyph("display", size: 17, color: connected ? .white : Theme.ink, weight: .medium)
                Text(connected ? "Підключено" : "Відключено").font(.system(size: 17, weight: .semibold))
            }.foregroundStyle(connected ? .white : Theme.ink)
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
                SFGlyph("chevron.left", size: 22, weight: .semibold)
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
                        .foregroundStyle(tab.host.isEmpty ? Theme.dim : Theme.ink)
                        .lineLimit(1).frame(maxWidth: .infinity)
                }.buttonStyle(.plain)
                Button { tab.reload() } label: {
                    SFGlyph("arrow.clockwise", size: 19, weight: .medium).frame(width: 52, height: height)
                }.buttonStyle(.plain)
            }
            .frame(height: height).glass(in: Capsule())
            GlassCircleButton(size: height, action: { prepareTabs() }) { TabsGlyph(color: Theme.ink) }
        }
        .frame(height: height)
    }

    private func prepareTabs() { browser.current.snapshot(size: .zero); model.route = .tabs }
    private func share(_ u: URL) {
        let vc = UIActivityViewController(activityItems: [u], applicationActivities: nil)
        UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first?.rootViewController?.present(vc, animated: true)
    }
}

/// Нижня панель як у Claude: без контейнера, п'ять іконок; активна — у «пігулці».
struct BottomBar: View {
    @EnvironmentObject var model: AppModel
    var height: CGFloat = 62

    var body: some View {
        HStack(spacing: 0) {
            escItem()
            item("keyboard", selected: model.keyboardOn) { model.toggleKeyboard() }
            item("doc.on.clipboard") { model.monitor.paste() }
            item("star") { model.browser.goHome() }
            item("plus") { model.browser.newTab() }
            item("gearshape") { model.route = .settings }
        }
        .frame(height: height)
    }

    private func escItem() -> some View {
        Button { model.monitor.key("Escape") } label: {
            Text("ESC").font(.system(size: 13, weight: .semibold)).tracking(0.6).foregroundStyle(Theme.faint)
                .frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }

    private func item(_ name: String, selected: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZStack {
                if selected { Capsule().fill(Theme.raised).frame(width: 56, height: 43) }
                SFGlyph(selected && name == "keyboard" ? "keyboard.fill" : name, size: 22, color: selected ? Theme.ink : Theme.faint)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}
