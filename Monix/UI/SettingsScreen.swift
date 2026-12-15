import SwiftUI

/// Налаштування: системні елементи (NavigationStack + Form, великий заголовок, системні картки),
/// як у BandFace. Значки — у кольорових плитках 30 pt.
struct SettingsScreen: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var s: SettingsStore
    @ObservedObject private var ab = AdBlockProgress.shared
    @State private var copied = false
    @AppStorage("showDiagnostics") private var showDiagnostics = false
    @State private var memRows: [(String, String)] = []
    private func refreshMem() { memRows = MemoryDiag.rows(tabs: model.browser.tabs.count, thumbBytes: model.browser.tabs.reduce(0) { $0 + ($1.thumbData?.count ?? 0) }) }
    @AppStorage("liquidGlass") private var liquidGlass = true
    @AppStorage("monitorTheme") private var monitorTheme = "system"
    @AppStorage("trackpadHints") private var trackpadHints = true

    var body: some View {
        NavigationStack {
            Form {
                Section("Трекпад") {
                    Picker("Розмір курсора", selection: $s.cursorScale) {
                        ForEach(1...3, id: \.self) { Text("\($0)×").tag($0) }
                    }.pickerStyle(.menu)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Швидкість курсора")
                        Slider(value: $s.cursorSpeed)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Швидкість прокрутки")
                        Slider(value: $s.scrollSpeed)
                    }
                    Toggle("Зворотна прокрутка", isOn: $s.reverseScroll)
                    Toggle("Підказки на трекпаді", isOn: $trackpadHints)
                }
                Section("Браузер") {
                    Picker(selection: $s.searchEngine) {
                        ForEach(SearchEngine.allCases) { Text($0.rawValue).tag($0) }
                    } label: { tileLabel("Пошукова система", .search) }.pickerStyle(.menu)
                    Picker(selection: $s.homePage) {
                        ForEach(HomePage.allCases) { Text($0.rawValue).tag($0) }
                    } label: { tileLabel("Домашня сторінка", .home) }.pickerStyle(.menu)
                }
                Section {
                    Picker(selection: $monitorTheme) {
                        Text("Системна").tag("system")
                        Text("Світла").tag("light")
                        Text("Темна").tag("dark")
                    } label: { themeLabel }.pickerStyle(.menu)
                    Toggle("Liquid Glass", isOn: $liquidGlass)
                } header: {
                    Text("Вигляд")
                } footer: {
                    Text("Тема — для застосунку і браузера на моніторі (він завжди без скла). Liquid Glass вимкнено: кнопки й панелі на телефоні без скла, плоскі напівпрозорі.")
                }
                Section("Зовнішній екран") {
                    Picker(selection: $s.resolution) {
                        ForEach(Resolution.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    } label: { tileLabel("Роздільність", .resolution) }.pickerStyle(.menu)
                    LabeledContent { Text(model.externalInfo) } label: { tileLabel("Зараз", .current) }
                }
                Section {
                    Toggle("Блокування реклами", isOn: Binding(get: { ab.on }, set: { ab.setOn($0) }))
                    if ab.on {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack { Text("Завантаження списків"); Spacer(); Text(listsText).foregroundStyle(.secondary) }
                            ProgressView(value: listsValue)
                        }
                        VStack(alignment: .leading, spacing: 8) {
                            HStack { Text("Компіляція правил"); Spacer(); Text(compileText).foregroundStyle(.secondary) }
                            if ab.compile == .running { ProgressView() } else { ProgressView(value: ab.compile == .done ? 1 : 0) }
                        }
                    }
                    LabeledContent("Правила") { Text(ab.on && ab.rules > 0 ? ab.rules.formatted() : "—") }
                    if ab.on {
                        NavigationLink {
                            AdListsScreen()
                        } label: {
                            LabeledContent("Списки правил") { Text(listsSummary).lineLimit(1) }
                        }
                    }
                } header: {
                    Text("Блокування реклами")
                } footer: {
                    Text(ab.on ? "Нові правила й перемикання блокування діють після перезапуску застосунку." : "Правила не завантажуються й не діють. Перемикання діє після перезапуску.")
                }
                Section {
                    Toggle("Діагностика", isOn: $showDiagnostics)
                    if showDiagnostics {
                        Button {
                            UIPasteboard.general.string = model.fsReport
                            copied = true
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copied = false }
                        } label: {
                            HStack { Text("Копіювати звіт"); Spacer(); Image(systemName: copied ? "checkmark" : "doc.on.doc") }
                        }
                        Button("Очистити звіт про відео") { model.clearVideoDump() }
                    }
                } header: {
                    Text("Діагностика")
                } footer: {
                    Text("Вимкнена діагностика нічого не збирає й не навантажує застосунок. Увімкніть її лише на час перевірки.")
                }
                if showDiagnostics {
                    Section {
                        ForEach(Array(memRows.enumerated()), id: \.offset) { _, r in
                            HStack { Text(r.0); Spacer(); Text(r.1).foregroundStyle(.secondary) }
                        }
                        Button("Скинути лічильники") { MemoryDiag.reset(); refreshMem() }
                    } header: {
                        Text("Пам'ять")
                    } footer: {
                        Text("Оновлюється раз на 2 секунди. «Перезапуски» — скільки разів система сама вимкнула сторінку через нестачу пам'яті.")
                    }
                    Section {
                        Text(model.fsReport).font(.system(size: 12, design: .monospaced)).foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }
                }
                Section("Фонове відтворення") {
                    Toggle(isOn: $s.backgroundPlayback) { tileLabel("Блокування екрана не зупиняє відео", .play) }
                }
            }
            .navigationTitle("Налаштування")
            .onAppear { refreshMem() }
            .onReceive(Timer.publish(every: 2, on: .main, in: .common).autoconnect()) { _ in if showDiagnostics { refreshMem() } }
            .toolbarTitleDisplayMode(.inlineLarge)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { confirmButton }
            }
        }
    }


    private var listsSummary: String {
        let names = AdBlock.catalog.filter { ab.isOn($0) }.map(\.name)
        return names.count > 2 ? "\(names[0]), \(names[1]) +\(names.count - 2)" : names.joined(separator: ", ")
    }
    private var listsValue: Double {
        if ab.listsTotal == 0 { return ab.rules > 0 ? 1 : 0 }
        return Double(ab.listsLoaded) / Double(ab.listsTotal)
    }
    private var listsText: String {
        if ab.listsTotal == 0 { return ab.rules > 0 ? "збережено" : "—" }
        return "\(ab.listsLoaded) з \(ab.listsTotal)"
    }
    private var compileText: String {
        switch ab.compile {
        case .idle: return "очікує"
        case .running: return "триває"
        case .done: return "готово"
        case .failed: return "помилка"
        }
    }

    @ViewBuilder private var confirmButton: some View {
        if #available(iOS 26, *) {
            Button(role: .confirm) { model.route = .control }
        } else {
            Button { model.route = .control } label: { Image(systemName: "checkmark") }
        }
    }

    /// Плитка «Тема», як у BandFace: помаранчева, коло з залитою лівою половиною.
    private var themeLabel: some View {
        Label {
            Text("Тема")
        } icon: {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(LinearGradient(colors: [Color(red: 0xFC / 255, green: 0xBB / 255, blue: 0x30 / 255), Color(red: 0xF8 / 255, green: 0x90 / 255, blue: 0x04 / 255)], startPoint: .top, endPoint: .bottom))
                ZStack {
                    Circle().strokeBorder(Color.white, lineWidth: 2)
                    Circle().fill(Color.white).frame(width: 11.6, height: 11.6)
                        .mask(HStack(spacing: 0) { Rectangle(); Color.clear })
                }.frame(width: 20, height: 20)
            }
            .frame(width: 30, height: 30)
        }
    }

    private func tileLabel(_ t: String, _ tile: Tile) -> some View {
        Label {
            Text(t)
        } icon: {
            ZStack {
                let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
                shape.fill(LinearGradient(colors: tile.colors, startPoint: .top, endPoint: .bottom))
                MXIcon(kind: tile.kind, color: .white, u: tile.scale, base: 1.9 / tile.scale)
                    .frame(width: 30, height: 30)
                    .offset(x: tile.shift.width, y: tile.shift.height)
            }
            .frame(width: 30, height: 30)
        }
    }

    /// Плитка: колір, значок, масштаб значка (найбільший розмір ≈ 16 pt) і зсув для оптичного центрування.
    /// Зсув = цільовий зсув з мокапа мінус центр габариту значка × масштаб (значок малюється від нуля, не від центру габариту).
    private enum Tile {
        case search, home, resolution, current, play

        var kind: MXIconKind {
            switch self {
            case .search: return .search
            case .home: return .home
            case .resolution, .current: return .display
            case .play: return .play
            }
        }
        var scale: CGFloat {
            switch self {
            case .search: return 0.89
            case .home, .resolution, .current: return 0.75
            case .play: return 0.897
            }
        }
        var shift: CGSize {
            switch self {
            case .search: return CGSize(width: -0.02, height: -0.01)
            case .home: return CGSize(width: 0, height: -1.04)
            case .resolution, .current: return CGSize(width: 0, height: -0.56)
            case .play: return CGSize(width: -0.8, height: 0.3)
            }
        }
        var colors: [Color] {
            func c(_ h: UInt32) -> Color { Color(red: Double(h >> 16 & 0xFF) / 255, green: Double(h >> 8 & 0xFF) / 255, blue: Double(h & 0xFF) / 255) }
            switch self {
            case .search: return [c(0x5AB0FF), c(0x0A6BE6)]
            case .home: return [c(0xFFB340), c(0xF08A0A)]
            case .resolution: return [c(0xC878F0), c(0x8A3CD2)]
            case .current: return [c(0x9A9AA0), c(0x6E6E74)]
            case .play: return [c(0x5CDC78), c(0x22A448)]
            }
        }
    }
}


/// Окремий екран: які списки AdGuard завантажувати. Base завжди разом із блокуванням, решта на вибір.
struct AdListsScreen: View {
    @ObservedObject private var ab = AdBlockProgress.shared
    @State private var confirmReset = false

    var body: some View {
        Form {
            Section("Основні") { ForEach(AdBlock.catalog.filter { !$0.regional }) { row($0) } }
            Section("Регіональні") { ForEach(AdBlock.catalog.filter { $0.regional }) { row($0) } }
            Section {
                Button("Скинути правила", role: .destructive) { confirmReset = true }
            } footer: {
                Text("Видаляє всі завантажені списки й скомпільовані правила та завантажує потрібні заново.")
            }
        }
        .navigationTitle("Списки правил")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Скинути правила?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Скинути", role: .destructive) { ab.reset() }
        }
    }

    private func row(_ l: AdBlock.List) -> some View {
        Toggle(isOn: Binding(get: { ab.isOn(l) }, set: { ab.set(l.id, $0) })) {
            VStack(alignment: .leading, spacing: 2) {
                Text(l.name)
                if l.always { Text("Завжди увімкнено").font(.caption).foregroundStyle(.secondary) }
            }
        }
        .disabled(l.always)
    }
}
