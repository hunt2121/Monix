import SwiftUI

struct ControlScreen: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var browser: BrowserStore
    @Environment(\.verticalSizeClass) private var vsc

    var body: some View {
        let landscape = vsc == .compact
        let m: CGFloat = landscape ? 48 : Theme.margin
        VStack(spacing: 0) {
            if !landscape && !model.keyboardOn { header.padding(.top, 8).padding(.bottom, 12) }
            TrackpadCard(landscape: landscape)
                .padding(.top, landscape || model.keyboardOn ? 8 : 0)
            Spacer().frame(height: 14)
            AddressRow(browser: browser, height: landscape ? 46 : 48)
            Spacer().frame(height: Theme.gap)
            BottomBar(height: landscape ? 54 : 62)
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
    var landscape: Bool

    var body: some View {
        let radius: CGFloat = landscape ? 26 : 30
        VStack(spacing: 0) {
            ZStack {
                TrackpadSurface()
                overlay.allowsHitTesting(false)
            }
            ClickRow(height: landscape ? 48 : 56)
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
            VStack(spacing: landscape ? 8 : 10) {
                hint("Тягніть,", "щоб рухати курсор")
                hint("Торкніться,", "щоб клікнути")
                if !landscape { hint("Утримуйте й тягніть,", "щоб виділити") }
                hint(landscape ? "Два пальці," : "Два пальці,", "щоб прокручувати")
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
