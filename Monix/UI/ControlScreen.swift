import SwiftUI

struct ControlScreen: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var browser: BrowserStore

    var body: some View {
        let m: CGFloat = Theme.margin
        VStack(spacing: 0) {
            if !model.keyboardOn { header.padding(.top, 8).padding(.bottom, 12) }
            TrackpadCard()
                .padding(.top, model.keyboardOn ? 8 : 0)
            Spacer().frame(height: 14)
            AddressRow(browser: browser, height: 48)
            Spacer().frame(height: Theme.gap)
            BottomBar(height: 62)
        }
        .padding(.horizontal, m)
        .background(KeyCapture(active: model.route == .control).frame(width: 0, height: 0))
    }

    private var header: some View {
        HStack {
            Text(verbatim: "MONIX").font(.system(size: 34, weight: .bold))
                .foregroundStyle(LinearGradient(colors: [
                    Color(red: 1.0, green: 0.878, blue: 0.4), Color(red: 1.0, green: 0.541, blue: 0.122),
                    Color(red: 1.0, green: 0.239, blue: 0.353), Color(red: 0.761, green: 0.302, blue: 1.0),
                    Color(red: 0.482, green: 0.361, blue: 1.0)], startPoint: .leading, endPoint: .trailing))
            Spacer()
            StatusButton(connected: model.externalConnected)
        }
    }
}

struct TrackpadCard: View {
    @EnvironmentObject var model: AppModel
    @AppStorage("trackpadHints") private var trackpadHints = true
    var body: some View {
        let radius: CGFloat = 30
        VStack(spacing: 0) {
            ZStack {
                TrackpadSurface()
                overlay.allowsHitTesting(false)
            }
            ClickRow(height: 56)
        }
        .background(Theme.card, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        // тонкий обідок, світліший угорі (як поле вводу в Claude)
        .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous)
            .strokeBorder(LinearGradient(colors: [Color(white: 74 / 255), Color(white: 30 / 255)], startPoint: .top, endPoint: .bottom), lineWidth: 0.9))
    }

    @ViewBuilder private var overlay: some View {
        if model.keyboardOn {
            Text("Трекпад").font(.system(size: 14)).foregroundStyle(Theme.faint)
        } else if !model.externalConnected {
            VStack(spacing: 8) {
                MXIcon(kind: .display, color: Theme.dim, u: 1.5)
                Text("Підключіть монітор").font(.system(size: 19, weight: .bold))
                Text("USB-C – HDMI або AirPlay").font(.system(size: 14)).foregroundStyle(Theme.dim)
            }
        } else {
            if trackpadHints {
                VStack(alignment: .leading, spacing: 22) {
                    hint("hand.point.up.left", "Тягніть", "щоб рухати курсор")
                    hint("hand.tap", "Торкніться", "щоб клікнути")
                    hint("hand.tap", "Утримуйте й тягніть", "щоб виділити")
                    hint("hand.point.up.braille", "Два пальці", "щоб прокручувати")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 40)
            }
        }
    }

    private func hint(_ icon: String, _ a: String, _ b: String) -> some View {
        HStack(spacing: 18) {
            Image(systemName: icon).font(.system(size: 26)).foregroundStyle(Color(white: 105 / 255)).frame(width: 34)
            VStack(alignment: .leading, spacing: 1) {
                Text(a).font(.system(size: 16, weight: .semibold)).foregroundStyle(Color(white: 140 / 255))
                Text(b).font(.system(size: 15)).foregroundStyle(Color(white: 105 / 255))
            }
        }
    }
}

/// Дві окремі кнопки: плоскі чорні, без обводки й без реакції на натискання; радіус 22 концентричний із карткою (30) при відступі 8.
struct ClickRow: View {
    @EnvironmentObject var model: AppModel
    var height: CGFloat
    var body: some View {
        HStack(spacing: 8) {
            button("Клік", 0)
            button("Правий клік", 2)
        }
        .padding(8)
        .frame(height: height + 16)
    }
    private func button(_ t: String, _ b: Int) -> some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            model.monitor.click(at: model.cursor.pos, button: b)
        } label: {
            Text(t).font(.system(size: 17, weight: .semibold)).foregroundStyle(Color(white: 245 / 255))
                .frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(NoPressStyle())
        .background(Color.black, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

/// Кнопка без жодної зміни вигляду при натисканні.
struct NoPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label }
}
