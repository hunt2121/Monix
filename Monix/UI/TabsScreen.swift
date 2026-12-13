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
                GlassCircleButton(size: 48, action: { browser.newTab(); model.route = .control }) {
                    Image(systemName: "plus").font(.system(size: 20, weight: .regular)).foregroundStyle(.white)
                }
                Spacer()
                ProminentCapsule(height: 48, action: { model.route = .control }) {
                    Text("Готово").font(.system(size: 17, weight: .semibold)).foregroundStyle(.white).frame(minWidth: 74)
                }
            }
            .padding(.horizontal, Theme.margin).padding(.top, 8)
        }
    }

    private func card(_ tab: BrowserTab) -> some View {
        let sel = tab.id == browser.selectedID
        return VStack(spacing: 0) {
            Group {
                if let img = tab.thumbnail { Image(uiImage: img).resizable().scaledToFill() }
                else { Rectangle().fill(Color(white: 0.9)).overlay(Image(systemName: "star").foregroundStyle(.gray)) }
            }
            .aspectRatio(16 / 9, contentMode: .fit).frame(maxWidth: .infinity).clipShape(RoundedRectangle(cornerRadius: 9)).padding(8)
            HStack {
                Text(tab.displayTitle).font(.system(size: 14, weight: .medium)).lineLimit(1)
                Spacer()
                Button { browser.close(tab.id) } label: { Image(systemName: "xmark").font(.system(size: 11, weight: .bold)).foregroundStyle(Theme.dim).frame(width: 28, height: 28) }.buttonStyle(.plain)
            }
            .padding(.horizontal, 12).padding(.bottom, 6)
        }
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(sel ? Theme.blue : .clear, lineWidth: 2))
        .onTapGesture { browser.select(tab.id); model.route = .control }
    }
}
