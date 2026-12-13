import SwiftUI
import UIKit

/// Поверхня трекпада: тягнути — рух, торкнутись — клік, утримати й тягнути — виділення, два пальці — прокрутка.
struct TrackpadSurface: UIViewRepresentable {
    @EnvironmentObject var model: AppModel
    func makeUIView(context: Context) -> TrackpadUIView {
        let v = TrackpadUIView(); v.model = model; return v
    }
    func updateUIView(_ v: TrackpadUIView, context: Context) { v.model = model }
}

final class TrackpadUIView: UIView {
    weak var model: AppModel?
    private enum Mode { case idle, pending, moving, dragging, scrolling }
    private var mode: Mode = .idle
    private var startTime = Date()
    private var startPoint = CGPoint.zero
    private var last = CGPoint.zero
    private var holdTimer: Timer?
    private let impact = UIImpactFeedbackGenerator(style: .light)

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        backgroundColor = .clear
    }
    required init?(coder: NSCoder) { fatalError() }

    private func centroid(_ touches: [UITouch]) -> CGPoint {
        let pts = touches.map { $0.location(in: self) }
        return CGPoint(x: pts.map(\.x).reduce(0, +) / CGFloat(pts.count), y: pts.map(\.y).reduce(0, +) / CGFloat(pts.count))
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        let all = Array(event?.touches(for: self) ?? touches)
        if all.count >= 2 {
            cancelHold(); if mode == .dragging { endDrag() }
            mode = .scrolling; last = centroid(all); return
        }
        mode = .pending; startTime = Date()
        startPoint = all[0].location(in: self); last = startPoint
        holdTimer = Timer.scheduledTimer(withTimeInterval: 0.35, repeats: false) { [weak self] _ in self?.beginDrag() }
    }

    private func beginDrag() {
        guard mode == .pending, let m = model else { return }
        mode = .dragging; impact.impactOccurred()
        m.monitor.mouseDown(at: m.cursor.pos)
    }
    private func endDrag() {
        guard let m = model else { return }
        m.monitor.mouseUp(at: m.cursor.pos)
    }
    private func cancelHold() { holdTimer?.invalidate(); holdTimer = nil }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let m = model else { return }
        let all = Array(event?.touches(for: self) ?? touches)
        let c = centroid(all)
        let dx = c.x - last.x, dy = c.y - last.y
        if all.count >= 2 {
            if mode != .scrolling { cancelHold(); if mode == .dragging { endDrag() }; mode = .scrolling }
            m.monitor.scroll(at: m.cursor.pos, dx: dx, dy: dy)
            last = c; return
        }
        if mode == .pending {
            if hypot(c.x - startPoint.x, c.y - startPoint.y) > 6 { cancelHold(); mode = .moving } else { return }
        }
        if mode == .moving || mode == .dragging { m.cursor.move(dx: dx, dy: dy) }
        last = c
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let m = model else { return }
        let remaining = (event?.touches(for: self) ?? []).filter { $0.phase != .ended && $0.phase != .cancelled }
        if !remaining.isEmpty && mode == .scrolling { last = centroid(Array(remaining)); return }
        cancelHold()
        switch mode {
        case .pending:
            if Date().timeIntervalSince(startTime) < 0.35 { impact.impactOccurred(); m.monitor.click(at: m.cursor.pos, button: 0) }
        case .dragging: endDrag()
        default: break
        }
        mode = .idle
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        cancelHold(); if mode == .dragging { endDrag() }; mode = .idle
    }
}
