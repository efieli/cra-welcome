import CoreGraphics
import Foundation
import simd

/// The mark in brand/cra-segments.svg (64 × 64) at any moment of its wink, as filled outlines. At rest its divisions are
/// the mark's own; on the way each colour is as long and as thick as the push has made it.
public enum CraMarkShape {
    public static let box: CGFloat = 64
    public static let center = CGPoint(x: 32, y: 32)
    /// How far the white sticker edge goes past a coloured stroke, and half the width of the outline look's line.
    public static let edge: CGFloat = 3.5
    public static let halfLine: CGFloat = 3.6 * scale
    /// From the wink's own lengths to the box.
    static let scale: CGFloat = 0.24
    static let toBox = CGAffineTransform(translationX: 32, y: 32).scaledBy(x: scale, y: scale).translatedBy(x: -200, y: -200)

    public enum Segment: Int, CaseIterable, Sendable {
        // In the order the mark draws them: each lies over the one before.
        case yellow, green, coral, blue
        /// Start and end in degrees, y down, read off the SVG's end points.
        var angles: (Double, Double) {
            switch self {
            case .yellow: return (120, 52)
            case .green: return (184, 114)
            case .coral: return (248, 178)
            case .blue: return (308, 242)
            }
        }
        public var hex: String {
            switch self {
            case .yellow: return "#f6c34a"
            case .green: return "#4fbe7e"
            case .coral: return "#f0574f"
            case .blue: return "#3f6df5"
            }
        }
    }
    /// The eyes come off yellow and turn into this.
    public static let eyeHex = Segment.green.hex

    public struct Piece {
        public var path: CGPath
        /// For an eye, how far it is from yellow (0) to `eyeHex` (1). Nil for the C.
        public var eye: Double?
    }

    /// What to fill for a segment, `grown` by that much in the box's units: the stroke first, then the eyes, which come off
    /// the yellow one.
    public static func pieces(_ s: Segment, of f: CraWink.Frame, grown: CGFloat = 0) -> [Piece] {
        let pen = Pen(frame: f, grown: Double(grown / scale))
        var out = [Piece(path: pen.stroke(s), eye: nil)]
        guard s == .yellow else { return out }
        func add(_ p: CGPath?, _ eye: Double?) { if let p { out.append(Piece(path: p, eye: eye)) } }
        let eyes = f.apart ? [f.left, f.right] : [f.right]
        // An eye about to drop in is reached for.
        if f.landing { for e in eyes where abs(e.long - e.short) < 9 { add(pen.reach(to: e), nil) } }
        for n in f.necks where n.from == .tip { add(pen.neck(n, from: true), nil) }
        for (i, e) in eyes.enumerated() {
            let me: CraWink.Neck.End = i == eyes.count - 1 ? .right : .left
            add(pen.eye(e), e.turned)
            for n in f.necks {
                if n.from == me { add(pen.neck(n, from: true), e.turned) }
                if n.to == me { add(pen.neck(n, from: false), e.turned) }
            }
        }
        return out
    }
}

/// Draws a frame's shapes, all `grown` by the same amount.
private struct Pen {
    typealias P = SIMD2<Double>
    let f: CraWink.Frame
    let g: Double
    private let r = CraWink.Motion.r
    /// The middle of each colour on the line, where its swell is at its fullest.
    private let middles: [Double]

    init(frame: CraWink.Frame, grown: Double) {
        f = frame
        g = grown
        middles = (0..<4).map { (frame.place(CraWink.joins[$0]) + frame.place(CraWink.joins[$0 + 1])) / 2 * frame.length }
    }

    private func path(_ draw: (CGMutablePath) -> Void) -> CGPath {
        let p = CGMutablePath()
        draw(p)
        p.closeSubpath()
        return p
    }
    private func cg(_ p: P) -> CGPoint { CGPoint(x: p.x, y: p.y).applying(CraMarkShape.toBox) }

    // MARK: The stroke

    /// Half the stroke's width `s` along the line.
    private func half(_ s: Double) -> Double {
        var swell = f.swell[0]
        for i in 0..<3 where s > middles[i] {
            swell = WelcomeEase.mix(f.swell[i], f.swell[i + 1], WelcomeEase.inOut((s - middles[i]) / max(1, middles[i + 1] - middles[i])))
        }
        let d = (f.length - s) / 48
        return r * (1 + swell) * (1 + f.gather * exp(-d * d))
    }

    /// The point `s` along the line and the way it runs there; straight on past either end.
    private func at(_ s: Double) -> (P, P) {
        let q = f.line, n = q.count - 1, i = s / f.length * Double(n), j = min(n - 1, max(0, Int(i.rounded(.down)))), k = i - Double(j)
        func way(_ a: Int, _ b: Int) -> P {
            let d = q[min(n, b)] - q[max(0, a)], l = simd_length(d)
            return l == 0 ? d : d / l
        }
        let a = way(j - 1, j + 1), b = way(j, j + 2)
        return (q[j] + (q[j + 1] - q[j]) * k, a + (b - a) * WelcomeEase.clamp(k))
    }

    /// A colour: round at the C's tips and softer where it is squeezed. Blue, squeezed right up, is a ball.
    func stroke(_ s: CraMarkShape.Segment) -> CGPath {
        let mix = WelcomeEase.mix, c = f.colours[3 - s.rawValue], soft = r * mix(1, min(1, c), CraWink.Feel.squeeze * 0.6)
        let (from, to) = s.angles, sa = f.place((308 - from) / 256) * f.length, sb = f.place((308 - to) / 256) * f.length
        let full = r + g
        func wide(_ s: Double) -> Double { half(s) + g }
        let ra = s == .blue ? wide(sa) : soft + g
        let rb = s == .yellow ? wide(sb) : s == .blue ? mix(soft + g, wide(sb), f.blueBall) : soft + g
        return path { p in
            var points: [CGPoint] = []
            func put(_ s: Double, _ v: Double) {
                let (a, d) = at(s)
                points.append(cg(a + P(-d.y, d.x) * (v * wide(s) / full)))
            }
            for i in 0...20 { let w = .pi / 2 + .pi * Double(i) / 20; put(sa + ra * cos(w), full * sin(w)) }
            for i in 0...40 { put(mix(sa, sb, Double(i) / 40), -full) }
            for i in 0...20 { let w = -.pi / 2 + .pi * Double(i) / 20; put(sb + rb * cos(w), full * sin(w)) }
            for i in 0...40 { put(mix(sb, sa, Double(i) / 40), full) }
            p.addLines(between: points)
        }
    }

    // MARK: The eyes

    func eye(_ e: CraWink.Eye) -> CGPath {
        Drops.round(e.at, max(0, e.long + g), max(0, e.short + g), stretch: e.stretch, heading: e.heading, lean: e.lean)
    }

    private func round(_ e: CraWink.Neck.End) -> (P, Double) {
        switch e {
        case .tip: return (f.line[f.line.count - 1], r * (1 + f.gather))
        case .right: return (f.right.at, f.right.radius)
        case .left: return (f.left.at, f.left.radius)
        }
    }

    /// One end's half of a neck, or the tail it is left with.
    func neck(_ n: CraWink.Neck, from: Bool) -> CGPath? {
        let (c, radius) = round(from ? n.from : n.to), (o, _) = round(from ? n.to : n.from)
        return Drops.neck(at: c, radius: radius, toward: o, thick: n.thick, tail: n.tail, grown: g)
    }

    /// The yellow end and an eye coming in.
    func reach(to e: CraWink.Eye) -> CGPath? { Drops.joined(f.line[f.line.count - 1], r + g, e.at, e.radius + g) }
}

/// Rounds that come off each other and join again like drops, for the wink and the kick.
enum Drops {
    typealias P = SIMD2<Double>
    private static func cg(_ p: P) -> CGPoint { CGPoint(x: p.x, y: p.y).applying(CraMarkShape.toBox) }
    private static func path(_ draw: (CGMutablePath) -> Void) -> CGPath {
        let p = CGMutablePath()
        draw(p)
        p.closeSubpath()
        return p
    }

    static func round(_ c: P, _ long: Double, _ short: Double, stretch: Double, heading: Double, lean: Double) -> CGPath {
        var m = CraMarkShape.toBox.translatedBy(x: c.x, y: c.y).rotated(by: heading)
            .scaledBy(x: 1 + stretch, y: 1 / (1 + stretch)).rotated(by: lean - heading)
        return CGPath(ellipseIn: CGRect(x: -long, y: -short, width: 2 * long, height: 2 * short), transform: &m)
    }

    /// The half of a neck that belongs to the round at `c`, or the tail it is left with.
    static func neck(at c: P, radius: Double, toward o: P, thick: Double, tail: Double?, grown g: Double) -> CGPath? {
        let d = distance(c, o)
        guard d >= 0.5 else { return nil }
        var h = d / 2, m = thick + g
        if let tail { h = WelcomeEase.mix(min(radius * 0.9, h), h, tail) }
        if m < 0 || tail != nil {
            h = WelcomeEase.mix(h, min(h, radius + g), WelcomeEase.clamp(-m / 3.6) * 0.6)
            m = 0
        }
        return side(c, radius + g, toward: atan2(o.y - c.y, o.x - c.x), h: h + (m > 0 ? 0.3 : 0), m: m)
    }

    /// It leaves the round along its own curve and meets the middle, `h` away and `m` thick; at 0 it ends in a point.
    private static func side(_ c: P, _ r: Double, toward w: Double, h: Double, m: Double) -> CGPath? {
        guard r > 0, h > 0 else { return nil }
        var u = max(0.66 * h, min(0.9 * h, 1.25 * r)), a = asin(min(1, m / r))
        func reach(_ a: Double) -> Double { (r - m * sin(a)) / cos(a) }
        if reach(a) < u {
            var b = Double.pi / 2 - 0.001
            for _ in 0..<24 { let k = (a + b) / 2; if reach(k) < u { a = k } else { b = k } }
        } else { u = reach(a) }
        if u > h {
            if m <= 0 || r * cos(a) >= h { return nil }
            u = h
        }
        func at(_ x: Double, _ y: Double) -> CGPoint { cg(c + P(x * cos(w) - y * sin(w), x * sin(w) + y * cos(w))) }
        return path { p in
            p.move(to: at(0, 0))
            p.addLine(to: at(r * cos(a), r * sin(a)))
            p.addQuadCurve(to: at(h, m), control: at(u, m))
            p.addLine(to: at(h, -m))
            p.addQuadCurve(to: at(r * cos(a), -r * sin(a)), control: at(u, -m))
        }
    }

    /// Two rounds near each other, joined like two drops.
    static func joined(_ a: P, _ ra: Double, _ b: P, _ rb: Double) -> CGPath? {
        let r = CraWink.Motion.r, d = distance(a, b), far = 2 * r + 26
        guard d >= 4, d <= far, ra > 0, rb > 0 else { return nil }
        let v = 0.55 * (1 - WelcomeEase.inOut((d - 1.15 * r) / (far - 1.15 * r)))
        guard v > 0.16 else { return nil }
        func angle(_ x: Double) -> Double { acos(max(-1, min(1, x))) }
        let over = d < ra + rb, u1 = over ? angle((ra * ra + d * d - rb * rb) / (2 * ra * d)) : 0, u2 = over ? angle((rb * rb + d * d - ra * ra) / (2 * rb * d)) : 0
        let w = atan2(b.y - a.y, b.x - a.x), t = angle((ra - rb) / d), aw = u1 + (t - u1) * v, bw = .pi - u2 - (.pi - u2 - t) * v
        func on(_ c: P, _ r: Double, _ h: Double) -> P { c + r * P(cos(h), sin(h)) }
        let p1 = on(a, ra, w + aw), p2 = on(b, rb, w + bw), p3 = on(b, rb, w - bw), p4 = on(a, ra, w - aw)
        let pull = min(v * 2.4, distance(p1, p2) / (ra + rb)) * min(1, 2 * d / (ra + rb)), q = Double.pi / 2
        return path { p in
            p.move(to: cg(p1))
            p.addCurve(to: cg(p2), control1: cg(on(p1, ra * pull, w + aw - q)), control2: cg(on(p2, rb * pull, w + bw + q)))
            p.addLine(to: cg(p3))
            p.addCurve(to: cg(p4), control1: cg(on(p3, rb * pull, w - bw - q)), control2: cg(on(p4, ra * pull, w - aw + q)))
        }
    }
}
