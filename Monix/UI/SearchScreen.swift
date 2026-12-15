import SwiftUI

struct SearchScreen: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var browser: BrowserStore
    @EnvironmentObject var favorites: FavoritesStore
    @State private var text = ""
    @State private var remote: [String] = []
    @FocusState private var focused: Bool
    @State private var task: Task<Void, Never>?

    private struct Row: Identifiable { let id = UUID(); var title: String; var side: String = ""; var url: String?; var blue = false }

    private var rows: [Row] {
        let q = text.trimmingCharacters(in: .whitespaces)
        var out: [Row] = []
        if q.isEmpty {
            out += favorites.items.prefix(5).map { Row(title: $0.name, side: "Вибране", url: $0.url) }
            return out
        }
        let low = q.lowercased()
        if let h = favorites.history.first(where: { $0.url.lowercased().contains(low) || $0.title.lowercased().contains(low) }) {
            out.append(Row(title: "\(URL(string: h.url)?.host ?? h.url) — \(h.title)", url: h.url, blue: true))
        } else if let u = browser.resolve(q), q.contains(".") && !q.contains(" ") {
            out.append(Row(title: q, url: u.absoluteString, blue: true))
        }
        out.append(contentsOf: remote.prefix(4).map { Row(title: $0) })
        out.append(contentsOf: favorites.items.filter { $0.name.lowercased().contains(low) }.prefix(2).map { Row(title: $0.name, side: "Вибране", url: $0.url) })
        if out.isEmpty || !out.contains(where: { $0.title == q }) { out.insert(Row(title: q), at: out.first?.blue == true ? 1 : 0) }
        return out
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    Text("ПРОПОЗИЦІЇ").font(.system(size: 12, weight: .medium)).foregroundStyle(Theme.dim).padding(.leading, 16)
                    VStack(spacing: 0) {
                        ForEach(Array(rows.enumerated()), id: \.element.id) { i, r in
                            if i > 0 { Divider().padding(.leading, 16) }
                            Button { commit(r) } label: {
                                HStack {
                                    Text(r.title).font(.system(size: 15)).foregroundStyle(r.blue ? Theme.blue : Theme.ink).lineLimit(1)
                                    Spacer()
                                    if !r.side.isEmpty { Text(r.side).font(.system(size: 13)).foregroundStyle(Theme.dim) }
                                }
                                .padding(.horizontal, 16).frame(height: 44).contentShape(Rectangle())
                            }.buttonStyle(.plain)
                        }
                    }
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
                }
                .padding(.horizontal, Theme.margin).padding(.top, 12)
            }
            HStack(spacing: Theme.gap) {
                HStack(spacing: 8) {
                    SFGlyph("magnifyingglass", size: 17, color: Theme.dim)
                    TextField("Пошук або адреса", text: $text)
                        .focused($focused).textInputAutocapitalization(.never).autocorrectionDisabled()
                        .keyboardType(.webSearch).submitLabel(.go).onSubmit { commit(Row(title: text)) }
                }
                .padding(.horizontal, 16).frame(height: 48).glass(in: Capsule())
                GlassCircleButton(size: 48, action: { model.route = .control }) {
                    SFGlyph("xmark", size: 18, weight: .medium)
                }
            }
            .padding(.horizontal, Theme.margin).padding(.top, 8).padding(.bottom, 8)
        }
        .onAppear { text = ""; model.searchText = ""; focused = true }
        .onDisappear { model.searchText = "" }
        .onChange(of: text) { _, v in model.searchText = v; suggest(v) }
    }

    private func commit(_ r: Row) {
        if let u = r.url, let url = URL(string: u) { browser.current.load(url) } else { browser.go(r.title) }
        model.route = .control
    }

    private func suggest(_ q: String) {
        task?.cancel()
        let s = q.trimmingCharacters(in: .whitespaces)
        guard !s.isEmpty, let e = s.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://suggestqueries.google.com/complete/search?client=firefox&q=\(e)") else { remote = []; return }
        task = Task {
            try? await Task.sleep(nanoseconds: 180_000_000)
            guard !Task.isCancelled, let (data, _) = try? await URLSession.shared.data(from: url),
                  let arr = try? JSONSerialization.jsonObject(with: data) as? [Any], arr.count > 1, let list = arr[1] as? [String] else { return }
            await MainActor.run { remote = list }
        }
    }
}
