# LAYOUT.md — зафіксований розклад

Тут записано **усі поточні відступи, розміри, вирівнювання й позиції** застосунку Monix (код екранів). Це затверджений стан.

## Правила

1. Кожен екран має статус: 🔒 (зафіксовано) або 🔓 (автор дозволив змінювати).
2. **Зміни в 🔒-екрані без дозволу автора заборонені.** Дозвіл — лише коли автор сам поставив 🔓 біля екрана в цьому файлі.
3. Перед кожним комітом запускається перевірка (`tools/layout_lock.py --check`): якщо в 🔒-екрані щось змінилось — коміт блокується, а зміна відкочується.
4. Після схваленої зміни: оновити знімок (`--update <файл>`) і повернути 🔒.
5. Нова стаття списку (новий екран чи файл) додається сюди лише зі згоди автора.

## Файл: Monix/UI/Components.swift — Monix: спільні елементи
Статус: 🔒

```
[var body] HStack(spacing: 11.44) {
[var body] Text(connected ? "Підключено" : "Відключено").font(.system(size: 17, weight: .semibold))
[var body] HStack(spacing: Theme.gap) {
[var body] HStack(spacing: 0) {
[var body] } label: { PageMenuGlyph().frame(width: 52, height: height) }
[var body] .font(.system(size: 18, weight: .medium))
[var body] .lineLimit(1).frame(maxWidth: .infinity)
[var body] }.buttonStyle(.plain)
[var body] SFGlyph("arrow.clockwise", size: 19, weight: .medium).frame(width: 52, height: height)
[var body] }.buttonStyle(.plain)
[var body] .frame(height: height).glass(in: Capsule())
[var body] .frame(height: height)
[var body] HStack(spacing: 0) {
[var body] .frame(height: height)
[func escItem] Text("ESC").font(.system(size: 13, weight: .semibold)).tracking(0.6).foregroundStyle(Theme.faint)
[func escItem] .frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
[func escItem] }.buttonStyle(.plain)
[func item] if selected { Capsule().fill(Theme.raised).frame(width: 56, height: 43) }
[func item] .frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
[func item] }.buttonStyle(.plain)
```

## Файл: Monix/UI/ControlScreen.swift — Monix: екран керування (трекпад, клавіатура)
Статус: 🔒

```
[var body] VStack(spacing: 0) {
[var body] if !model.keyboardOn { header.padding(.top, 8).padding(.bottom, 12) }
[var body] .padding(.top, model.keyboardOn ? 8 : 0)
[var body] Spacer().frame(height: 14)
[var body] Spacer().frame(height: Theme.gap)
[var body] .padding(.horizontal, m)
[var body] .background(KeyCapture(active: model.route == .control).frame(width: 0, height: 0))
[var body] Text(verbatim: "MONIX").font(.system(size: 34, weight: .bold))
[var body] Spacer()
[var body] VStack(spacing: 0) {
[var body] .background(Theme.card, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
[var body] .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
[var body] .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous)
[var body] .strokeBorder(Theme.cardEdge, lineWidth: 0.9))
[var body] Text("Трекпад").font(.system(size: 14)).foregroundStyle(Theme.faint)
[var body] VStack(spacing: 8) {
[var body] Text("Підключіть монітор").font(.system(size: 19, weight: .bold))
[var body] Text("USB-C – HDMI або AirPlay").font(.system(size: 14)).foregroundStyle(Theme.dim)
[var body] VStack(alignment: .leading, spacing: 22) {
[var body] .frame(maxWidth: .infinity, alignment: .leading)
[var body] .padding(.leading, 40)
[func hint] HStack(spacing: 18) {
[func hint] Text(icon).font(.system(size: 26)).grayscale(1).opacity(0.6).frame(width: 34).offset(y: 1.3)
[func hint] VStack(alignment: .leading, spacing: 1) {
[func hint] Text(a).font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.hintTitle)
[func hint] Text(b).font(.system(size: 15)).foregroundStyle(Theme.hintBody)
[var body] HStack(spacing: 8) {
[var body] .padding(8)
[var body] .frame(height: height + 16)
[func button] Text(t).font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.ink)
[func button] .frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
[func button] .buttonStyle(NoPressStyle())
[func button] .background(Theme.clickFill, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
```

## Файл: Monix/UI/Icons.swift — Monix: значки (геометрія)
Статус: 🔒

```
[var body] .frame(width: 40 * u, height: 40 * u)
[func rr] private func rr(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> Path {
[func rr] Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r, style: .continuous)
[func draw] let st = StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round)
[func stroke] func stroke(_ p: Path, _ k: CGFloat = 1) { c.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: w * k, lineCap: .round, lineJoin: .round)) }
[func stroke] let body = rr(-11.5, -7.5, 23, 15, 4)
[func stroke] l.stroke(space, with: .color(.black), style: StrokeStyle(lineWidth: w * 0.9, lineCap: .round))
[func stroke] c.stroke(body, with: .color(color), style: st)
[func stroke] l.stroke(rr(-8, -8.5, 16, 19.5, 4.2), with: .color(color), style: st)
[func stroke] stroke(rr(-4.6, -11.2, 9.2, 5.2, 2.4))
[func stroke] c.fill(rr(-9.5, -8.5, 8, 8, 2.4), with: .color(color))
[func stroke] l.stroke(rr(bx, bx, s, s, r), with: .color(color), style: st)
[func stroke] l.fill(rr(fx - gap - w / 2, fx - gap - w / 2, s + 2 * gap + w, s + 2 * gap + w, r + gap + w / 2), with: .color(.black))
[func stroke] stroke(rr(fx, fx, s, s, r))
[func stroke] stroke(rr(-11, -8.5, 22, 15, 3.6)); stroke(poly([pt(-4.5, 10), pt(4.5, 10)]))
```

## Файл: Monix/UI/SearchScreen.swift — Monix: пошук
Статус: 🔒

```
[var body] VStack(spacing: 0) {
[var body] VStack(alignment: .leading, spacing: 8) {
[var body] Text("ПРОПОЗИЦІЇ").font(.system(size: 12, weight: .medium)).foregroundStyle(Theme.dim).padding(.leading, 16)
[var body] VStack(spacing: 0) {
[var body] if i > 0 { Divider().padding(.leading, 16) }
[var body] Text(r.title).font(.system(size: 15)).foregroundStyle(r.blue ? Theme.blue : Theme.ink).lineLimit(1)
[var body] Spacer()
[var body] if !r.side.isEmpty { Text(r.side).font(.system(size: 13)).foregroundStyle(Theme.dim) }
[var body] .padding(.horizontal, 16).frame(height: 44).contentShape(Rectangle())
[var body] }.buttonStyle(.plain)
[var body] .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
[var body] .padding(.horizontal, Theme.margin).padding(.top, 12)
[var body] HStack(spacing: Theme.gap) {
[var body] HStack(spacing: 8) {
[var body] .padding(.horizontal, 16).frame(height: 48).glass(in: Capsule())
[var body] .padding(.horizontal, Theme.margin).padding(.top, 8).padding(.bottom, 8)
```

## Файл: Monix/UI/SettingsScreen.swift — Monix: Налаштування
Статус: 🔒

```
[var body] VStack(alignment: .leading, spacing: 4) {
[var body] VStack(alignment: .leading, spacing: 4) {
[var body] VStack(alignment: .leading, spacing: 8) {
[var body] HStack { Text("Завантаження списків"); Spacer(); Text(listsText).foregroundStyle(.secondary) }
[var body] VStack(alignment: .leading, spacing: 8) {
[var body] HStack { Text("Компіляція правил"); Spacer(); Text(compileText).foregroundStyle(.secondary) }
[var body] LabeledContent("Списки правил") { Text(listsSummary).lineLimit(1) }
[var body] HStack { Text("Копіювати діагностику"); Spacer(); Image(systemName: copied ? "checkmark" : "doc.on.doc") }
[var body] Text(model.fsReport).font(.system(size: 12, design: .monospaced)).foregroundStyle(.secondary)
[var body] .toolbarTitleDisplayMode(.inlineLarge)
[var body] RoundedRectangle(cornerRadius: 8, style: .continuous)
[var body] Circle().strokeBorder(Color.white, lineWidth: 2)
[var body] Circle().fill(Color.white).frame(width: 11.6, height: 11.6)
[var body] .mask(HStack(spacing: 0) { Rectangle(); Color.clear })
[var body] }.frame(width: 20, height: 20)
[var body] .frame(width: 30, height: 30)
[func tileLabel] let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
[func tileLabel] .frame(width: 30, height: 30)
[func tileLabel] .offset(x: tile.shift.width, y: tile.shift.height)
[func tileLabel] .frame(width: 30, height: 30)
[var body] .navigationBarTitleDisplayMode(.inline)
[func row] VStack(alignment: .leading, spacing: 2) {
[func row] if l.always { Text("Завжди увімкнено").font(.caption).foregroundStyle(.secondary) }
```

## Файл: Monix/UI/TabsScreen.swift — Monix: вкладки
Статус: 🔒

```
[var body] VStack(spacing: 0) {
[var body] VStack(alignment: .leading, spacing: 0) {
[var body] Text("Вкладки").font(.system(size: 34, weight: .bold)).padding(.top, 8).padding(.bottom, 12)
[var body] LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
[var body] .padding(.horizontal, Theme.margin)
[var body] Spacer()
[var body] Text("Готово").font(.system(size: 17, weight: .semibold)).foregroundStyle(.white).frame(minWidth: 74)
[var body] .padding(.horizontal, Theme.margin).padding(.top, 8)
[func card] return VStack(spacing: 0) {
[func card] if let img = tab.thumbnail { Image(uiImage: img).resizable().scaledToFill() }
[func card] .aspectRatio(16 / 9, contentMode: .fit).frame(maxWidth: .infinity).clipShape(RoundedRectangle(cornerRadius: 9)).padding(8)
[func card] Text(tab.displayTitle).font(.system(size: 14, weight: .medium)).lineLimit(1)
[func card] Spacer()
[func card] Button { browser.close(tab.id) } label: { Image(systemName: "xmark").font(.system(size: 11, weight: .bold)).foregroundStyle(Theme.dim).frame(width: 28, height: 28) }.buttonStyle(.plain)
[func card] .padding(.horizontal, 12).padding(.bottom, 6)
[func card] .background(Theme.card, in: RoundedRectangle(cornerRadius: 16))
[func card] .overlay(RoundedRectangle(cornerRadius: 16).stroke(sel ? Theme.blue : .clear, lineWidth: 2))
```

## Файл: Monix/UI/Theme.swift — Monix: тема, кольори
Статус: 🔒

```
[func body] content.background(.ultraThinMaterial, in: shape).overlay(shape.stroke(Theme.glassEdge, lineWidth: 0.8))
[func body] content.background(.ultraThinMaterial, in: shape).overlay(shape.stroke(Theme.glassEdge, lineWidth: 0.8))
[var body] Button(action: action) { content().frame(width: size, height: size).contentShape(Circle()) }
[var body] .buttonStyle(.plain)
[var body] content().frame(height: height).padding(.horizontal, 18)
[var body] .overlay(Capsule().stroke(Color.white.opacity(0.35), lineWidth: 0.8))
[var body] }.buttonStyle(.plain)
[var body] let o = SFInk.offset(name, size: size, weight: weight)
[var body] return Image(systemName: name).font(.system(size: size, weight: weight)).foregroundStyle(color).offset(x: o.width, y: o.height)
[var body] var body: some View { SFGlyph("square.on.square", size: 22 * u, color: color).frame(width: 26 * u, height: 26 * u) }
```

