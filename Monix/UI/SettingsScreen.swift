import SwiftUI

struct SettingsScreen: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var s: SettingsStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Налаштування").font(.system(size: 34, weight: .bold))
                    Spacer()
                    Button { model.route = .control } label: {
                        MXIcon(kind: .check, color: .white)
                            .frame(width: 44, height: 44).background(Theme.blue, in: Circle())
                            .overlay(Circle().stroke(Color.white.opacity(0.35), lineWidth: 0.8))
                    }.buttonStyle(.plain)
                }.padding(.top, 8).padding(.bottom, 4)

                section("Трекпад") {
                    row("Розмір курсора") { seg(["1×", "2×", "3×"], index: s.cursorScale - 1) { s.cursorScale = $0 + 1 } }
                    row("Швидкість курсора") { Slider(value: $s.cursorSpeed).tint(Theme.blue).frame(width: 152) }
                    row("Швидкість прокрутки") { Slider(value: $s.scrollSpeed).tint(Theme.blue).frame(width: 152) }
                    row("Зворотна прокрутка") { Toggle("", isOn: $s.reverseScroll).labelsHidden().tint(Theme.green) }
                }
                section("Браузер") {
                    row("Пошукова система") {
                        Menu { ForEach(SearchEngine.allCases) { e in Button(e.rawValue) { s.searchEngine = e } } } label: { value(s.searchEngine.rawValue) }
                    }
                    row("Домашня сторінка") {
                        Menu { ForEach(HomePage.allCases) { h in Button(h.rawValue) { s.homePage = h } } } label: { value(s.homePage.rawValue) }
                    }
                }
                section("Зовнішній екран") {
                    row("Роздільність") {
                        seg(Resolution.allCases.map(\.rawValue), index: Resolution.allCases.firstIndex(of: s.resolution) ?? 1) { s.resolution = Resolution.allCases[$0] }
                    }
                    row("Зараз") { value(model.externalInfo) }
                }
                section("Діагностика повного екрана") {
                    Text(model.fsReport).font(.system(size: 12, design: .monospaced)).foregroundStyle(Theme.dim)
                        .textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading).padding(14)
                }
                section("Фонове відтворення") {
                    row("Блокування екрана не зупиняє відео") { Toggle("", isOn: $s.backgroundPlayback).labelsHidden().tint(Theme.green) }
                }
            }
            .padding(.horizontal, Theme.margin)
        }
    }

    private func section<C: View>(_ title: String, @ViewBuilder _ c: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title.uppercased()).font(.system(size: 12, weight: .medium)).foregroundStyle(Theme.dim).padding(.leading, 14)
            VStack(spacing: 0, content: c).background(Theme.card, in: RoundedRectangle(cornerRadius: 10))
        }.padding(.top, 20)
    }

    private func row<T: View>(_ t: String, @ViewBuilder _ trailing: () -> T) -> some View {
        HStack { Text(t).font(.system(size: 15)); Spacer(minLength: 8); trailing() }
            .padding(.horizontal, 16).frame(minHeight: 44)
    }

    private func value(_ t: String) -> some View { Text(t).font(.system(size: 15)).foregroundStyle(Theme.dim) }

    private func seg(_ items: [String], index: Int, _ set: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 2) {
            ForEach(items.indices, id: \.self) { i in
                Button { set(i) } label: {
                    Text(items[i]).font(.system(size: 12, weight: .medium)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity).frame(height: 24)
                        .background(i == index ? Color(red: 70 / 255, green: 74 / 255, blue: 86 / 255) : .clear, in: RoundedRectangle(cornerRadius: 7))
                }.buttonStyle(.plain)
            }
        }
        .padding(2).frame(width: 232).background(Theme.raised, in: RoundedRectangle(cornerRadius: 8))
    }
}
