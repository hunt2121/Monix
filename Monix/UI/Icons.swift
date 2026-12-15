import SwiftUI

/// Набір іконок у стилі Claude (геометрія 1-в-1 з макета): однорідний штрих, округлі кінці.
/// Координати — від центру іконки (одиниця = 1 pt при u = 1), штрих = base × u.
enum MXIconKind { case display, search, home, play }

struct MXIcon: View {
    var kind: MXIconKind
    var color: Color = .white
    var u: CGFloat = 1
    /// Базова товщина штриха (у макеті 2.0; для нижньої панелі 1.75).
    var base: CGFloat = 2.0

    var body: some View {
        Canvas { ctx, size in
            let w = base * u
            var c = ctx
            c.translateBy(x: size.width / 2, y: size.height / 2)
            c.scaleBy(x: u, y: u)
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
        case .display:
            stroke(rr(-11, -8.5, 22, 15, 3.6)); stroke(poly([pt(-4.5, 10), pt(4.5, 10)]))
        case .home:
            stroke(poly([pt(-11, 1), pt(0, -9.5), pt(11, 1)])); stroke(poly([pt(-7.5, -1.5), pt(-7.5, 10), pt(7.5, 10), pt(7.5, -1.5)]))
            stroke(poly([pt(-2.6, 10), pt(-2.6, 4), pt(2.6, 4), pt(2.6, 10)]))
        case .play:
            stroke(poly([pt(-5, -8.5), pt(-5, 8.5), pt(9, 0)], closed: true))
        case .search:
            stroke(poly(arc(-1.5, -1.5, 7.5, 0, 360), closed: true)); stroke(poly([pt(4, 4), pt(9.5, 9.5)]), 1.1)
        }
    }
}
