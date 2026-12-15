import SwiftUI

struct TabsScreen: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var browser: BrowserStore

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Вкладки").font(.system(size: 34, weight: .bold)).padding(.top, 8).padding(.bottom, 12)
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                        ForEach(browser.tabs) { tab in card(tab) }
                    }
                }
                .padding(.horizontal, Theme.margin)
            }
            HStack {
                Button { browser.newTab(); model.route = .control } label: {
                    SFGlyph("plus", size: 22, weight: .medium).frame(width: 48, height: 48).contentShape(Circle())
                }
                .buttonStyle(.plain)
                .background(Theme.card, in: Circle())
                .overlay(Circle().stroke(Theme.glassEdge, lineWidth: 1))
                Spacer()
                ProminentCapsule(height: 48, action: { model.route = .control }) {
                    Text("Готово").font(.system(size: 17, weight: .semibold)).foregroundStyle(.white).frame(minWidth: 74)
                }
            }
            .padding(.horizontal, Theme.margin).padding(.top, 8)
        }
    }

    /// Фон кола хрестика: темна (60,60,62), світла (236,236,241).
    private static let chip = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(white: 60 / 255, alpha: 1) : UIColor(red: 236 / 255, green: 236 / 255, blue: 241 / 255, alpha: 1) })

    private func card(_ tab: BrowserTab) -> some View {
        let sel = tab.id == browser.selectedID
        return VStack(spacing: 0) {
            // мініатюра на всю ширину картки, співвідношення ≈1,7:1 (як у мокапі)
            // Розмір задає порожня основа, а мініатюра лише накладається й обрізається: інакше природна ширина картинки розпирає колонку.
            Color.clear.frame(maxWidth: .infinity).aspectRatio(1.7, contentMode: .fit)
                .overlay {
                    if let img = tab.thumbnail { Image(uiImage: img).resizable().scaledToFill() }
                    else { Rectangle().fill(Color(white: 0.9)).overlay(Image(systemName: "star").foregroundStyle(.gray)) }
                }
                .clipped()
            // нижня смуга: значок сайту, назва й адреса, хрестик праворуч по центру смуги
            HStack(spacing: 8) {
                SiteTile(host: tab.host.isEmpty ? tab.displayTitle : tab.host, size: 26)
                VStack(alignment: .leading, spacing: 2) {
                    Text(tab.displayTitle).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                    if !tab.host.isEmpty { Text(tab.host).font(.system(size: 11)).foregroundStyle(Theme.dim).lineLimit(1) }
                }
                Spacer(minLength: 0)
                Button { browser.close(tab.id) } label: {
                    CloseMark().stroke(Theme.dim, style: StrokeStyle(lineWidth: 1.5, lineCap: .round)).frame(width: 8, height: 8)
                        .frame(width: 26, height: 26).background(Self.chip, in: Circle())
                }.buttonStyle(.plain)
            }
            .padding(.leading, 10).padding(.trailing, 8).frame(height: 50)
        }
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 20))
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(sel ? Theme.blue : Theme.glassEdge, lineWidth: sel ? 2 : 1))
        .onTapGesture { browser.select(tab.id); model.route = .control }
    }
}
