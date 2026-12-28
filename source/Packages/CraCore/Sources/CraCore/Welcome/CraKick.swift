import CoreGraphics
import Foundation
import simd

/// Cra's C kicking a ball. Blue is squeezed up and pushes the other colours along until the yellow end lets go of a drop,
/// which flies over the C while the C slides round to meet it. It lands on the blue end and its push opens the C again.
///
/// The motion was tuned by hand in an HTML page, and this is a port of it, in that page's lengths as `CraWink` is. The line
/// never leaves the C's own ring: it slides along it and its colours open and close. Colours run from blue to yellow.
public enum CraKick {
    /// How it moves. Seconds here are before `speed`.
    enum Feel {
        static let speed = 1.2
        /// The push up to the kick, and when in it yellow begins to come along, 0 to 1.
        static let run = 0.41, join = 0.75
        /// How far each colour is squeezed at the kick, 0 to 1, and then blue and yellow as they wait for the ball.
        static let blue = 0.77, crush = 0.28, small = 0.55, wait = 0.75, yellow = 0.54
        /// How much of the squeeze shows in the rounds between the colours.
        static let squeeze = 0.95
        /// How the colours bulge as they are pushed, and how hard the knocks are.
        static let react = 1.7, knock = 2.0
        /// Where the ball leaves and lands, in degrees up from level.
        static let kick = 22.0, receive = 3.0
        /// The ball: how high above the C, how long in the air, its size, how much its speed stretches it.
        static let high = 130.0, air = 1.91, size = 26.0, smear = 2.0
        /// Its pace along the way, 1 being gravity's own: leaving, rising, at the top, falling, landing.
        static let pace = [2.2, 1.5, 1.2, 2, 2.3]
        /// How long it hangs on to yellow, and how far that stretches.
        static let drip = 0.1, goo = 15.0
        /// The landing: how much it squeezes blue, how long it takes to cross a colour, how far the C slides past its place.
        static let cushion = 0.8, shove = 0.05, slide = 23.0
        /// Opening again.
        static let open = 0.54, bounce = 1.05, settle = 1.15, hold = 0.55
    }

    /// From the first move to the C at rest again.
    public static let length = Motion.shared.end / Feel.speed
    /// When the ball leaves and lands, in seconds from the start.
    public static let kicks = Motion.shared.kicks / Feel.speed, lands = Motion.shared.lands / Feel.speed

    /// The plain C before and after.
    public static func frame(at t: Double) -> Frame { t > 0 && t < length ? Motion.shared.frame(t * Feel.speed) : rest }
    public static let rest = Motion.shared.frame(0)

    /// One moment of it.
    public struct Frame: Sendable {
        /// Where the yellow end is on the ring and how far round the line goes, in radians.
        var yellow, span: Double
        /// How open each colour is, 1 at rest, and how much thicker.
        var colours, swell: [Double]
        public internal(set) var ball: Ball?
    }

    public struct Ball: Sendable {
        var at: SIMD2<Double>
        var radius, stretch, heading: Double
        /// On its way up it belongs to yellow, on the way down to blue.
        var rising: Bool
        /// The neck to the yellow end: how thick, then nil and how much is left of the tails.
        var neck: (thick: Double, tail: Double?)?
        /// Its middle in the mark's box.
        public var center: CGPoint { CGPoint(x: at.x, y: at.y).applying(CraMarkShape.toBox) }
    }

    /// How squeezed a colour must be to be a ball.
    static func round(_ c: Double) -> Double { WelcomeEase.clamp((0.45 - c) / 0.25) }
}

// MARK: The motion

extension CraKick {
    struct Motion: Sendable {
        static let shared = Motion()

        static let r = CraWink.Motion.r, middle = CraWink.Motion.middle
        /// The C's own ring, and on it yellow's place and how far round the C goes.
        static let ring: (radius: Double, yellow: Double, span: Double) = {
            let p = CraWinkPoses.lines[0].points, y = p[p.count - 1] - middle, b = p[0] - middle, a = atan2(y.y, y.x)
            return (simd_length(y), a, atan2(b.y, b.x) + 2 * .pi - a)
        }()
        static func onRing(_ a: Double) -> SIMD2<Double> { middle + ring.radius * SIMD2(cos(a), sin(a)) }

        /// When the ball leaves, when it lands, and when all is still.
        let kicks = Feel.run, lands, end: Double
        /// The colours at the kick, waiting for the ball, and with it just landed.
        private let kicked = [1 - max(Feel.blue, Feel.crush), 1 - Feel.crush, 1 - Feel.crush, 1 - Feel.small]
        private let waiting = [1 - Feel.wait, 1 - Feel.crush, 1 - Feel.crush, 1 - Feel.yellow]
        private let landed: [Double]
        /// Where yellow is at the kick and waiting, and the ball's two ends and the height of its top.
        private let kickAngle = -Feel.kick * .pi / 180, waitAngle: Double
        private let from, to: SIMD2<Double>
        private let top = 100 - Feel.high
        /// Blue's road to the kick: `pack` is all the squeezing there is, `knee` how softly yellow then joins, `pace` its speed there.
        private let pack, knee, way, pace: Double
        /// When the ball has gone each step of its way.
        private var times = [0.0]
        private static let steps = 240
        /// When the push reaches each colour, and when the ball's neck snaps.
        private var knocks: [Double] = []
        private var snap = Double.infinity

        init() {
            let ring = Self.ring, up = (180 + Feel.receive) * .pi / 180
            from = Self.onRing(kickAngle)
            to = Self.onRing(up)
            let a = (from.y - top).squareRoot(), b = (to.y - top).squareRoot(), peak = a / (a + b)
            for i in 0..<Self.steps {
                let w = (Double(i) + 0.5) / Double(Self.steps)
                times.append(times[i] + Feel.air / Double(Self.steps) / Self.pace(w, peak: peak))
            }
            let raw = times[Self.steps], flight = max(0.6, raw)
            times = times.map { $0 * flight / raw }
            lands = kicks + flight
            end = lands + 4 * Feel.shove + Feel.open + Feel.hold + 0.3
            waitAngle = up - CraWink.total(waiting) * ring.span
            let k = kicked[0]
            landed = waiting.enumerated().map { i, v in
                i > 0 ? v * (1 - 0.22 * Feel.cushion) : min(v, WelcomeEase.mix(v, k, Feel.cushion))
            }
            pack = (1 - CraWink.total(kicked)) * ring.span
            way = pack + ring.yellow - kickAngle
            knee = max(0.02, Feel.join * 0.98 * min(pack, ring.yellow - kickAngle))
            // Slower than the ball, or it would run into it.
            let slower = 0.42 * 2 * (from.y - top) * (a + b) / a / Feel.air / ring.radius * Feel.pace[0]
            pace = min(5, slower, 2.4 * way / Feel.run)

            knocks = (0..<4).map { i in
                var a = 0.0, b = Feel.run
                for _ in 0..<20 { let m = (a + b) / 2; if CraWink.turn(along(m), i) < 0.6 { a = m } else { b = m } }
                return b
            }
            snap = kicks + 0.6
            for t in stride(from: kicks, to: kicks + 0.6, by: 1.0 / 480) where gone(distance(ball(t), Self.onRing(yellow(t))), t) > 0.93 {
                snap = t
                break
            }
        }

        // MARK: The line

        /// Blue sets off and never stops or turns back until the ball is gone; the rest follows from how far it has come.
        private func pushed(_ t: Double) -> Double { CraWink.Motion.hermite(0, 0, way, pace, Feel.run, WelcomeEase.clamp(t / Feel.run)) }
        /// Yellow begins to move before the squeezing is over, so there is no moment when nothing moves.
        private func carried(_ t: Double) -> Double {
            let d = pushed(t) - pack + knee
            return d <= 0 ? 0 : d < 2 * knee ? d * d / (4 * knee) : d - knee
        }
        /// How many colours the push has crossed, for the room it has taken up.
        private func along(_ t: Double) -> Double {
            let room = Self.ring.span - pushed(t) + carried(t)
            var a = -CraWink.soft, b = 4 + CraWink.soft
            for _ in 0..<22 { let m = (a + b) / 2; if CraWink.total(squeezed(m)) * Self.ring.span > room { a = m } else { b = m } }
            return (a + b) / 2
        }
        private func squeezed(_ x: Double) -> [Double] { (0..<4).map { WelcomeEase.mix(1, kicked[$0], CraWink.turn(x, $0)) } }

        /// The yellow end: carried forward to the kick, over to the left while the ball is up, and pushed home.
        private func yellow(_ t: Double) -> Double {
            let ease = WelcomeEase.inOut, mix = WelcomeEase.mix, home = Self.ring.yellow
            if t < kicks { return home - carried(t) }
            if t < lands {
                return mix(kickAngle - pace * (1 - exp(-34 * (t - kicks))) / 34, waitAngle, ease(over(t)))
            }
            let z = t - lands, across = 4 * Feel.shove, slide = Feel.slide * .pi / 180
            return mix(waitAngle, home - slide, ease((z - across * 0.2) / (across * 0.95))) + slide * ease((z - across) / (Feel.open * 0.7))
        }
        /// How far through the slide to the other side.
        private func over(_ t: Double) -> Double { (t - kicks - 0.05) / (lands - kicks - 0.1) }

        private func colours(_ t: Double) -> [Double] {
            let mix = WelcomeEase.mix, soft = CraWink.soft
            if t < kicks { return squeezed(along(t)) }
            if t <= kicks + 0.05 { return kicked }
            if t < lands {
                let p = over(t)
                return (0..<4).map { mix(kicked[$0], waiting[$0], WelcomeEase.inOut($0 == 3 ? (p - 0.3) / 0.7 : (p - [0.2, 0.1, 0][$0]) / 0.8)) }
            }
            // The ball lands: blue is squeezed into a ball and pushes red, then green, then yellow, as before the kick.
            let z = t - lands, across = 4 * Feel.shove, s = z - across
            if s <= 0 {
                let x = mix(-soft, 4 + soft, 1 - pow(1 - WelcomeEase.clamp(z / across), 1.5))
                return (0..<4).map { mix(waiting[$0], landed[$0], CraWink.turn(x, $0)) }
            }
            // And back: they open one after the other from yellow to blue, which goes a little too far.
            let d = Feel.open, v = 0.25 * Feel.bounce / d
            let x = mix(-soft, 4 + soft, s < d ? CraWink.Motion.hermite(0, 0, 1, v, d, s / d) : 1)
            let past = s < d ? 0 : (CraWink.Motion.spring(1, v * 4, 1, s - d, 2.6 * Feel.settle, 0.42) - 1) * calm(t)
            return (0..<4).map { mix(landed[$0], 1, CraWink.turn(x, 3 - $0)) + ($0 == 0 ? past : 0) }
        }
        private func calm(_ t: Double) -> Double { WelcomeEase.inOut((end - t) / 0.3) }

        /// Each colour bulges as it is squeezed, thins as it is let go and swings a little, from how its length has just
        /// changed; the push and the landing add a knock.
        private func swell(_ t: Double) -> [Double] {
            var out = [0.0, 0, 0, 0], last = colours(max(0, t))
            let reach = 0.36, n = 12
            for j in 1...n {
                let a = reach * Double(j) / Double(n), was = colours(max(0, t - a)), m = a - reach / Double(n) / 2, w = exp(-9 * m) * cos(15 * m)
                for i in 0..<4 { out[i] += (was[i] - last[i]) * w }
                last = was
            }
            return out.enumerated().map { i, f in
                func hit(_ z: Double) -> Double { z <= 0 ? 0 : 0.9 * exp(-9 * z) * sin(16 * z) * (1 - 0.18 * Double(i)) }
                let knock = hit(t - lands - 0.045 * Double(i)) + Feel.knock * hit(t - knocks[i])
                return max(-0.14, min(0.26, Feel.react * 0.34 * (f + knock))) * calm(t)
            }
        }

        // MARK: The ball

        /// Between the five values of `Feel.pace`, smoothly.
        private static func pace(_ w: Double, peak: Double) -> Double {
            let p = [0, peak / 2, peak, (1 + peak) / 2, 1]
            var i = 0
            while i < 3, w > p[i + 1] { i += 1 }
            let k = WelcomeEase.clamp((w - p[i]) / (p[i + 1] - p[i]))
            return exp(WelcomeEase.mix(log(Feel.pace[i]), log(Feel.pace[i + 1]), k * k * (3 - 2 * k)))
        }
        private func gone(_ d: Double, _ t: Double) -> Double {
            1 - (1 - WelcomeEase.clamp((d - 0.3 * Self.r) / (0.75 * Self.r + Feel.goo))) * (1 - pow(WelcomeEase.clamp((t - kicks) / Feel.drip), 3))
        }
        private func ball(_ t: Double) -> SIMD2<Double> {
            let s = t - kicks, n = Self.steps
            var v = s <= 0 ? 0.0 : 1.0
            if s > 0, s < times[n] {
                var a = 0, b = n
                while b - a > 1 { let m = (a + b) / 2; if times[m] <= s { a = m } else { b = m } }
                v = (Double(a) + (s - times[a]) / (times[b] - times[a])) / Double(n)
            }
            let u = v - max(-0.6, min(1, (Feel.drip - 0.22) / 0.2)) * 0.9 * v * pow(1 - v, 3)
            let a = (from.y - top).squareRoot(), b = (to.y - top).squareRoot(), m = a / (a + b)
            let y = u < m ? top + (from.y - top) * pow(1 - u / m, 2) : top + (to.y - top) * pow((u - m) / (1 - m), 2)
            // It starts exactly the way the yellow end points.
            let lean = 2 * (from.y - top) / m * tan(kickAngle) - (to.x - from.x)
            return SIMD2(WelcomeEase.mix(from.x, to.x, u) + lean * u * pow(1 - u, 2), y)
        }

        func frame(_ t: Double) -> Frame {
            let ease = WelcomeEase.inOut, mix = WelcomeEase.mix, c = colours(t), y = yellow(t)
            var f = Frame(yellow: y, span: CraWink.total(c) * Self.ring.span, colours: c, swell: swell(t))
            guard t >= kicks, t < lands else { return f }
            let p = ball(t), v = (ball(t + 0.004) - ball(t - 0.004)) / 0.008, k = t - snap
            let tip = Self.onRing(y), blue = Self.onRing(y + f.span)
            let size = mix(mix(Self.r, Feel.size, ease(k / 0.2)), Self.r, ease((t - lands + 0.14) / 0.14))
            let stretch = Feel.smear * min(0.2, simd_length(v) / 4200) * ease(k / 0.12) * ease((distance(p, blue) - 40) / 45)
            var b = Ball(at: p, radius: size, stretch: stretch, heading: atan2(v.y, v.x), rising: t < (kicks + lands) / 2)
            if k < 0 {
                b.neck = (0.92 * min(Self.r * (1 + f.swell[3]), size) * (1 - pow(gone(distance(p, tip), t) / 0.93, 1.7)), nil)
            } else if k < 0.15 {
                b.neck = (0, 1 - ease(k / 0.15))
            }
            f.ball = b
            return f
        }
    }
}

// MARK: The outlines

extension CraMarkShape {
    /// What to fill for a segment at a moment of the kick, `grown` by that much in the box's units.
    public static func pieces(_ s: Segment, of f: CraKick.Frame, grown: CGFloat = 0) -> [CGPath] {
        let pen = KickPen(f: f, g: Double(grown / scale))
        var out = [pen.stroke(s)]
        guard let b = f.ball, s == (b.rising ? .yellow : .blue) else { return out }
        let tip = CraKick.Motion.onRing(f.yellow), radius = b.radius + pen.g
        if !b.rising, let p = Drops.joined(CraKick.Motion.onRing(f.yellow + f.span), pen.r + pen.g, b.at, radius) { out.append(p) }
        let ends = [(tip, pen.r * (1 + f.swell[3]), b.at), (b.at, b.radius, tip)]
        let necks = ends.map { e in b.neck.flatMap { Drops.neck(at: e.0, radius: e.1, toward: e.2, thick: $0.thick, tail: $0.tail, grown: pen.g) } }
        if let p = necks[0] { out.append(p) }
        out.append(Drops.round(b.at, max(0, radius), max(0, radius), stretch: b.stretch, heading: b.heading, lean: 0))
        if let p = necks[1] { out.append(p) }
        return out
    }
}

private struct KickPen {
    let f: CraKick.Frame
    let g: Double
    let r = CraKick.Motion.r

    private var length: Double { f.span * CraKick.Motion.ring.radius }
    /// Where a share of the C's stroke (0 the blue end, 1 the yellow) now is along the line.
    private func place(_ m: Double) -> Double {
        var y = 0.0
        for i in 0..<4 {
            let share = CraWink.joins[i + 1] - CraWink.joins[i]
            y += f.colours[i] * WelcomeEase.clamp((m - CraWink.joins[i]) / share) * share
        }
        return y / CraWink.total(f.colours) * length
    }

    /// A colour: round at the C's tips and softer where it is squeezed. At either tip, squeezed right up, it is a ball.
    func stroke(_ s: CraMarkShape.Segment) -> CGPath {
        let mix = WelcomeEase.mix, c = f.colours[3 - s.rawValue], (from, to) = s.angles, full = r + g, length = length
        let sa = place((308 - from) / 256), sb = place((308 - to) / 256)
        let middles = (0..<4).map { (place(CraWink.joins[$0]) + place(CraWink.joins[$0 + 1])) / 2 }
        func half(_ s: Double) -> Double {
            var swell = f.swell[0]
            for i in 0..<3 where s > middles[i] {
                swell = mix(f.swell[i], f.swell[i + 1], WelcomeEase.inOut((s - middles[i]) / max(1, middles[i + 1] - middles[i])))
            }
            return r * (1 + swell)
        }
        let soft = r * mix(mix(1, min(1, c), CraKick.Feel.squeeze * 0.6), 1, CraKick.round(c)) + g
        // As long as it is thin, and the other way round: a ball that is squeezed keeps its size.
        func long(_ s: Double) -> Double { 2 * r - half(s) + g }
        let ra = s == .blue ? long(sa) : s == .yellow ? mix(soft, long(sa), CraKick.round(f.colours[3])) : soft
        let rb = s == .yellow ? long(sb) : s == .blue ? mix(soft, long(sb), CraKick.round(f.colours[0])) : soft
        var points: [CGPoint] = []
        func put(_ s: Double, _ v: Double) {
            let on = min(length, max(0, s)), a = f.yellow + f.span * (1 - on / length), way = SIMD2(sin(a), -cos(a))
            let p = CraKick.Motion.onRing(a) + way * (s - on) + SIMD2(cos(a), sin(a)) * (v * (half(s) + g) / full)
            points.append(CGPoint(x: p.x, y: p.y).applying(CraMarkShape.toBox))
        }
        for i in 0...20 { let w = .pi / 2 + .pi * Double(i) / 20; put(sa + ra * cos(w), full * sin(w)) }
        for i in 0...40 { put(mix(sa, sb, Double(i) / 40), -full) }
        for i in 0...20 { let w = -.pi / 2 + .pi * Double(i) / 20; put(sb + rb * cos(w), full * sin(w)) }
        for i in 0...40 { put(mix(sb, sa, Double(i) / 40), full) }
        let p = CGMutablePath()
        p.addLines(between: points)
        p.closeSubpath()
        return p
    }
}
