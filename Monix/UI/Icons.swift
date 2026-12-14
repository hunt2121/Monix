import SwiftUI

/// Набір іконок у стилі Claude (геометрія 1-в-1 з макета): однорідний штрих, округлі кінці.
/// Координати — від центру іконки (одиниця = 1 pt при u = 1), штрих = base × u.
enum MXIconKind { case keyboard, keyboardFilled, paste, star, plus, gear, back, reload, pageMenu, tabs, display, check, close, search, home, play }

struct MXIcon: View {
    var kind: MXIconKind
    var color: Color = .white
    var u: CGFloat = 1
    /// Базова товщина штриха (у макеті 2.0; для нижньої панелі 1.75).
    var base: CGFloat = 2.0
    var mirrored = false

    var body: some View {
        Canvas { ctx, size in
            let w = base * u
            var c = ctx
            c.translateBy(x: size.width / 2, y: size.height / 2)
            c.scaleBy(x: (mirrored ? -1 : 1) * u, y: u)
            draw(&c, w / u)
        }
        .frame(width: 40 * u, height: 40 * u)
    }

    private func rr(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> Path {
        Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r, style: .continuous)
    }
    private func arc(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat, _ a0: Double, _ a1: Double) -> [CGPoint] {
        (0...48).map { i in
            let a = (a0 + (a1 - a0) * Double(i) / 48) * .pi / 180
            return CGPoint(x: cx + r * CGFloat(cos(a)), y: cy + r * CGFloat(sin(a)))
        }
    }
    private func poly(_ pts: [CGPoint], closed: Bool = false) -> Path {
        var p = Path(); guard let f = pts.first else { return p }
        p.move(to: f); pts.dropFirst().forEach { p.addLine(to: $0) }
        if closed { p.closeSubpath() }
        return p
    }
    private func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    private func draw(_ c: inout GraphicsContext, _ w: CGFloat) {
        let st = StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round)
        func stroke(_ p: Path, _ k: CGFloat = 1) { c.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: w * k, lineCap: .round, lineJoin: .round)) }
        switch kind {
        case .keyboard, .keyboardFilled:
            let filled = kind == .keyboardFilled
            let body = rr(-11.5, -7.5, 23, 15, 4)
            var marks = Path()
            for i in 0..<4 { marks.addEllipse(in: CGRect(x: -6 + CGFloat(i) * 4 - 1.15, y: -2.2 - 1.15, width: 2.3, height: 2.3)) }
            for i in 0..<3 { marks.addEllipse(in: CGRect(x: -4 + CGFloat(i) * 4 - 1.15, y: 1.6 - 1.15, width: 2.3, height: 2.3)) }
            let space = poly([pt(-5, 5), pt(5, 5)])
            if filled {
                c.drawLayer { l in
                    l.fill(body, with: .color(color))
                    l.blendMode = .clear
                    l.fill(marks, with: .color(.black))
                    l.stroke(space, with: .color(.black), style: StrokeStyle(lineWidth: w * 0.9, lineCap: .round))
                }
            } else {
                c.stroke(body, with: .color(color), style: st)
                c.fill(marks, with: .color(color))
                stroke(space, 0.9)
            }
        case .paste:
            c.drawLayer { l in
                l.stroke(rr(-8, -8.5, 16, 19.5, 4.2), with: .color(color), style: st)
                l.blendMode = .clear
                l.fill(Path(CGRect(x: -5, y: -11.5, width: 10, height: 5)), with: .color(.black))
            }
            stroke(rr(-4.6, -11.2, 9.2, 5.2, 2.4))
        case .star:
            let pts = (0..<10).map { i -> CGPoint in
                let r: CGFloat = i % 2 == 0 ? 11 : 4.9; let a = (-90 + 36 * Double(i)) * .pi / 180
                return pt(r * CGFloat(cos(a)), r * CGFloat(sin(a)) + 0.6)
            }
            stroke(poly(pts, closed: true))
        case .plus:
            stroke(poly([pt(-9, 0), pt(9, 0)]), 1.05); stroke(poly([pt(0, -9), pt(0, 9)]), 1.05)
        case .gear:
            var pts: [CGPoint] = []
            for i in 0..<8 {
                let a = 2 * Double.pi * Double(i) / 8
                for (da, r) in [(-0.30, 7.6), (-0.17, 10.6), (0.17, 10.6), (0.30, 7.6)] { pts.append(pt(CGFloat(r * cos(a + da)), CGFloat(r * sin(a + da)))) }
            }
            stroke(poly(pts, closed: true))
            stroke(poly(arc(0, 0, 3.6, 0, 360), closed: true))
        case .back:
            stroke(poly([pt(3.5, -8.5), pt(-4.5, 0), pt(3.5, 8.5)]), 1.2)
        case .reload:
            let r: CGFloat = 7.8, a1 = 250.0
            stroke(poly(arc(0, 0, r, -40, a1)))
            let t = a1 * .pi / 180
            let tx = r * CGFloat(cos(t)), ty = r * CGFloat(sin(t))
            let dx = -CGFloat(sin(t)), dy = CGFloat(cos(t))
            for s in [-1.0, 1.0] {
                let ang = atan2(-dy, -dx) + CGFloat(s) * 42 * .pi / 180
                stroke(poly([pt(tx, ty), pt(tx + 5.2 * cos(ang), ty + 5.2 * sin(ang))]))
            }
        case .pageMenu:
            c.fill(rr(-9.5, -8.5, 8, 8, 2.4), with: .color(color))
            stroke(poly([pt(1.5, -4.5), pt(9.5, -4.5)])); stroke(poly([pt(-9, 1.5), pt(9.5, 1.5)])); stroke(poly([pt(-9, 7), pt(4.5, 7)]))
        case .tabs:
            let s: CGFloat = 13, r: CGFloat = 4, gap: CGFloat = 1.6, o = s + 4.5
            let bx = -o / 2, fx = o / 2 - s
            c.drawLayer { l in
                l.stroke(rr(bx, bx, s, s, r), with: .color(color), style: st)
                l.blendMode = .clear
                l.fill(rr(fx - gap - w / 2, fx - gap - w / 2, s + 2 * gap + w, s + 2 * gap + w, r + gap + w / 2), with: .color(.black))
            }
            stroke(rr(fx, fx, s, s, r))
        case .display:
            stroke(rr(-11, -8.5, 22, 15, 3.6)); stroke(poly([pt(-4.5, 10), pt(4.5, 10)]))
        case .home:
            stroke(poly([pt(-11, 1), pt(0, -9.5), pt(11, 1)])); stroke(poly([pt(-7.5, -1.5), pt(-7.5, 10), pt(7.5, 10), pt(7.5, -1.5)]))
            stroke(poly([pt(-2.6, 10), pt(-2.6, 4), pt(2.6, 4), pt(2.6, 10)]))
        case .play:
            stroke(poly([pt(-5, -8.5), pt(-5, 8.5), pt(9, 0)], closed: true))
        case .check:
            stroke(poly([pt(-8, 0.5), pt(-2.5, 6.5), pt(8.5, -6.5)]), 1.25)
        case .close:
            stroke(poly([pt(-7, -7), pt(7, 7)]), 1.1); stroke(poly([pt(-7, 7), pt(7, -7)]), 1.1)
        case .search:
            stroke(poly(arc(-1.5, -1.5, 7.5, 0, 360), closed: true)); stroke(poly([pt(4, 4), pt(9.5, 9.5)]), 1.1)
        }
    }
}
