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
            if model.keyboardOn { ModifierRow().padding(.horizontal, -m + 6).padding(.top, 4) }
        }
        .padding(.horizontal, m)
        .background(KeyCapture(active: model.route == .control).frame(width: 0, height: 0))
    }

    private var header: some View {
        HStack {
            Text("Monix").font(.system(size: 34, weight: .bold))
            Spacer()
            StatusButton(connected: model.externalConnected)
        }
    }
}

struct TrackpadCard: View {
    @EnvironmentObject var model: AppModel
    var body: some View {
        let radius: CGFloat = 30
        VStack(spacing: 0) {
            ZStack {
                TrackpadSurface()
                overlay.allowsHitTesting(false)
            }
            ClickRow(height: 56)
        }
        .background(Theme.card, in: RoundedRectangle(cornerRadius: radius))
        .clipShape(RoundedRectangle(cornerRadius: radius))
        .overlay(RoundedRectangle(cornerRadius: radius).stroke(Color.white.opacity(0.16), lineWidth: 0.6))
    }

    @ViewBuilder private var overlay: some View {
        if model.keyboardOn {
            Text("Трекпад").font(.system(size: 14)).foregroundStyle(Theme.faint)
        } else if !model.externalConnected {
            VStack(spacing: 8) {
                Image(systemName: "display").font(.system(size: 42, weight: .light)).foregroundStyle(Theme.dim)
                Text("Підключіть монітор").font(.system(size: 19, weight: .bold))
                Text("USB-C – HDMI або AirPlay").font(.system(size: 14)).foregroundStyle(Theme.dim)
            }
        } else {
            VStack(spacing: 10) {
                hint("Тягніть,", "щоб рухати курсор")
                hint("Торкніться,", "щоб клікнути")
                hint("Утримуйте й тягніть,", "щоб виділити")
                hint("Два пальці,", "щоб прокручувати")
            }
        }
    }

    private func hint(_ a: String, _ b: String) -> some View {
        HStack(spacing: 4) {
            Text(a).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.trackText).frame(maxWidth: .infinity, alignment: .trailing)
            Text(b).font(.system(size: 15)).foregroundStyle(Theme.trackDim).frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct ClickRow: View {
    @EnvironmentObject var model: AppModel
    var height: CGFloat
    var body: some View {
        VStack(spacing: 0) {
            Rectangle().fill(Color.white.opacity(0.14)).frame(height: 0.8)
            HStack(spacing: 0) {
                button("Клік", 0)
                Rectangle().fill(Color.white.opacity(0.14)).frame(width: 0.8)
                button("Правий клік", 2)
            }.frame(height: height - 0.8)
        }
    }
    private func button(_ t: String, _ b: Int) -> some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            model.monitor.click(at: model.cursor.pos, button: b)
        } label: {
            Text(t).font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.trackText)
                .frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}
