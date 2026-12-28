import CoreGraphics
import Foundation
import simd

// Cra's C making a face, as numbers. Blue is squeezed into a ball that pushes the other colours along; the yellow end
// swings up and lets go of two drops, which become the eyes; one winks. On the way back each eye drops into the yellow
// end: the first knocks it home, the second knocks the rest of the C open again.
//
// The motion was tuned by hand in an HTML page, and this is a port of it. Lengths are that page's: the C is a circle of
// radius 75 round (200, 200), y down. `CraMarkShape` turns a frame into outlines and scales them to the mark's 64 pt box.

/// Where everything is `t` seconds into the wink. A plain C before and after.
public enum CraWink {
    /// How the motion feels. Seconds here are before `speed`.
    enum Feel {
        static let speed = 1.2
        /// How much the swing up starts and ends slowly, 0 to 1.
        static let ease = 0.9
        /// How hard the yellow end throws the eyes.
        static let impulse = 1.65
        static let bounce = 0.65, settle = 0.6

        // The push from blue to yellow.
        /// How long it takes to cross one colour.
        static let step = 0.2
        /// How far each colour is squeezed, 0 to 1. From 0.9 up blue is a ball.
        static let crush = 0.67, crushBlue = 0.95
        /// How much of the squeeze shows in the rounds between the colours.
        static let squeeze = 0.95

        // The drops.
        /// How long an eye hangs on, how far its neck stretches, how much smaller it starts.
        static let hangs = 0.24, stretch = 50.0, bud = 0.42
        /// Between the two eyes on the way out, and how long each is in the air.
        static let between = 0.09, flight = 0.68

        // The face.
        static let eyeGap = 72.0, eyeHeight = 44.0, eyeTilt = 6.0, eyeRadius = 26.0
        /// How far the right eye leans as it shuts.
        static let lean = -20.0
        static let beforeWink = 0.6, wink = 0.26, afterWink = 0.45

        // The way back.
        /// Between the two landings, and how long the blue end takes to get home after the second.
        static let landings = 0.26, home = 0.45
        static let hop = 1.25, push = 2.0
        /// How far past its place the second landing drives the yellow end.
        static let dock = 0.26
    }

    /// From the first move to the C at rest again.
    public static let length: Double = Motion.shared.end / Feel.speed

    /// When things happen, in seconds from the start: for tests, and for anything that has to land with them.
    public enum Beat {
        static let motion = Motion.shared
        public static let firstEyeOff = (motion.wait + motion.cuts[1]) / Feel.speed
        public static let winkStarts = (motion.wait + motion.winkAt) / Feel.speed
        public static let eyesLeave = (motion.wait + motion.leave) / Feel.speed
        public static let firstLanding = (motion.wait + motion.land1) / Feel.speed
        public static let secondLanding = (motion.wait + motion.land2) / Feel.speed
    }

    public static func frame(at t: Double) -> Frame { t > 0 && t < length ? Motion.shared.frame(t * Feel.speed) : rest }
    /// The plain C.
    public static let rest = Motion.shared.frame(0)

    /// One moment of it.
    public struct Frame: Sendable {
        /// The middle of the stroke, blue end to yellow end, in even steps, and its length.
        var line: [SIMD2<Double>]
        var length: Double
        /// How long each colour is against the C's, 1 at rest, and how much thicker. Blue first.
        var colours: [Double]
        var swell: [Double]
        /// How much of a ball the blue end is on the way in.
        var blueBall = 0.0
        /// How much thicker the yellow end is as it gathers for a throw.
        var gather = 0.0
        /// The far eye, which leaves first, and the near one, which winks.
        var left: Eye, right: Eye
        var necks: [Neck] = []
        var landing = false
        /// The two eyes are not in the same place.
        var apart = false

        /// Where a share of the C's stroke (0 the blue end, 1 the yellow) now is on `line`.
        func place(_ m: Double) -> Double {
            var y = 0.0
            for i in 0..<4 {
                let share = joins[i + 1] - joins[i], into = WelcomeEase.clamp((m - joins[i]) / share)
                y += colours[i] * into * share
            }
            return y / CraWink.total(colours)
        }
    }

    public struct Eye: Sendable {
        var at: SIMD2<Double>
        /// Half its width and half its height, and how far it leans, in radians.
        var long, short, lean: Double
        /// How much it is stretched by its speed, and which way.
        var stretch = 0.0, heading = 0.0
        /// From yellow, 0, to the eyes' own green, 1.
        var turned = 0.0
        var radius: Double { min(long, short) }
    }

    /// What still joins an eye to what it came off: a neck `thick` in the middle, or the two tails it leaves when it snaps.
    struct Neck: Sendable {
        enum End: Sendable { case tip, right, left }
        var from, to: End
        var thick: Double
        /// 1 as it snaps, 0 once the tails are gone. Nil before.
        var tail: Double?
    }

    /// Where the colours meet, as shares of the line. Blue, coral, green, yellow.
    static let joins = [0, 0.246, 0.496, 0.746, 1]
    static func total(_ c: [Double]) -> Double {
        var y = 0.0
        for i in 0..<4 { y += c[i] * (joins[i + 1] - joins[i]) }
        return y
    }

    /// How far colour `i` is through its turn once the push has crossed `x` colours. The turns overlap a little and always
    /// add up to one speed, so it runs on from colour to colour without stopping.
    static func turn(_ x: Double, _ i: Int) -> Double {
        func ramp(_ x: Double) -> Double { x <= -soft ? 0 : x >= soft ? x : (x + soft) * (x + soft) / (4 * soft) }
        return ramp(x - Double(i)) - ramp(x - Double(i) - 1)
    }
    static let soft = 0.35
}

/// The stroke at one moment: its length, its yellow end and the direction it runs in at each step from the blue one.
/// Turning directions rather than sliding points keeps it even all the way from the C to the smile.
struct WinkLine {
    static let steps = 64
    /// Length, x, y, then the directions, so whole lines can be mixed and sprung.
    var v: [Double]
    var length: Double { v[0] }
    var tip: SIMD2<Double> { SIMD2(v[1], v[2]) }

    var points: [SIMD2<Double>] {
        let step = length / Double(Self.steps)
        var p = [SIMD2<Double>(0, 0)]
        p.reserveCapacity(Self.steps + 1)
        for i in 0..<Self.steps {
            let way = SIMD2<Double>(cos(v[3 + i]), sin(v[3 + i]))
            p.append(p[i] + way * step)
        }
        let move = tip - p[Self.steps]
        return p.map { $0 + move }
    }
}

/// A drawn curve, travelled the way something thrown would: slow at the top, faster the lower it is.
struct WinkPath {
    /// A point with its handles, as in a drawing program.
    struct Anchor {
        var at, before, after: SIMD2<Double>
        init(_ x: Double, _ y: Double, before: (Double, Double)? = nil, after: (Double, Double)? = nil) {
            at = SIMD2(x, y)
            self.before = before.map { SIMD2($0.0, $0.1) } ?? at
            self.after = after.map { SIMD2($0.0, $0.1) } ?? at
        }
        func moved(_ d: SIMD2<Double>) -> Anchor {
            var a = self
            a.at += d; a.before += d; a.after += d
            return a
        }
    }

    private(set) var points: [SIMD2<Double>] = []
    private var times = [0.0]

    /// `drift` keeps it moving at the top.
    init(_ anchors: [Anchor], drift: Double) {
        for (n, (a, b)) in zip(anchors, anchors.dropFirst()).enumerated() {
            for i in (n == 0 ? 0 : 1)...60 {
                let t = Double(i) / 60, m = 1 - t
                let near = a.at * (m * m * m) + a.after * (3 * m * m * t), far = b.before * (3 * m * t * t) + b.at * (t * t * t)
                points.append(near + far)
            }
        }
        let top = points.map(\.y).min() ?? 0
        for (a, b) in zip(points, points.dropFirst()) {
            times.append(times[times.count - 1] + distance(a, b) / (drift + (a.y + b.y) / 2 - top).squareRoot())
        }
    }

    func at(_ u: Double) -> SIMD2<Double> {
        let s = WelcomeEase.clamp(u) * times[times.count - 1]
        var i = 0
        while i < times.count - 2, times[i + 1] < s { i += 1 }
        return points[i] + (points[i + 1] - points[i]) * ((s - times[i]) / (times[i + 1] - times[i]))
    }
}

// MARK: The motion

extension CraWink {
    struct Motion: Sendable {
        static let shared = Motion()

        /// Half the stroke's width.
        static let r = 25.0
        static let middle = SIMD2<Double>(200, 200)
        /// When the first eye leaves, and how long the swing from the C to the smile takes.
        static let throwAt = 0.5, swing = 7.0 / 6

        // Set up once, from `Feel`.
        private let times: [Double]
        private var keys: [WinkLine]
        let c: WinkLine, smile: WinkLine
        private let cRing, smileRing: [(radius: Double, angle: Double)]
        let winkAt, leave, land1, land2: Double
        /// `wait` holds the swing back until the push has crossed to yellow; `squeezed` is when all four are.
        private(set) var wait = 0.0, squeezed = 0.0, end = 0.0
        private let still: Double
        /// When each eye's neck snaps: the right one, then the left.
        private(set) var cuts: [Double] = [.infinity, .infinity]
        private let paths: [Way]

        private struct Way: Sendable {
            let rest, low: SIMD2<Double>
            let out, back: WinkPath
            let leaves, returns, lands: Double
        }

        // The eyes' paths as they were drawn: the right eye's, then the left's.
        private static let out: [[WinkPath.Anchor]] = [
            [.init(298.79, 200.13, after: (328.98, 119.31)), .init(286.18, 97.41, before: (304.22, 102.88), after: (264.35, 90.78)),
             .init(224.85, 128.43, before: (233.35, 104.17))],
            [.init(284.22, 238.14, after: (348.69, 159.27)), .init(210.81, 98.06, before: (273.84, 98.04), after: (179.76, 98.07)),
             .init(144.32, 147.88, before: (151.58, 112.94))],
        ]
        /// From the crouch over the top into the yellow end.
        private static let back: [[WinkPath.Anchor]] = [
            [.init(221.85, 137.43, after: (228.21, 124.87)), .init(259.42, 96.38, before: (243.07, 98.81), after: (313.24, 88.39)),
             .init(291.66, 186, before: (299, 156.24))],
            [.init(141.33, 156.88, after: (148.53, 144.43)), .init(220.14, 100.31, before: (192.76, 105.78), after: (302.5, 83.84)),
             .init(243.02, 261.06, before: (305.84, 210.48))],
        ]

        init() {
            let mix = WelcomeEase.mix, poses = CraWinkPoses.lines, n = WinkLine.steps
            c = poses[0]
            smile = poses[7]
            let whole = poses[0].length, last = poses[7].v
            keys = poses
            for i in 4...6 {
                // The drawing squeezed the line far more on its way: it keeps most of its length, so its colours do too.
                let p = poses[i], drawn = p.length / whole, kept = 1 - (1 - drawn) * Feel.squeeze
                let toSmile = 0.55 * WelcomeEase.clamp((kept - drawn) / 0.45), drop = i == 6 ? 0 : (Feel.impulse - 1) * 0.22
                var v = p.v
                v[0] = whole * kept
                for j in 0..<n { v[3 + j] = mix(p.v[3 + j], last[3 + j], toSmile) - drop * (1 - Double(j) / Double(n)) }
                keys[i] = WinkLine(v: v)
            }
            times = [0, 1.0 / 6, 2.0 / 6, 0.5, 4.0 / 6, 5.0 / 6, 1, Self.swing]

            winkAt = max(Self.swing, Self.throwAt + Feel.between + Feel.flight + 0.1) + Feel.beforeWink
            leave = winkAt + Feel.wink + 0.12 + Feel.afterWink
            land1 = leave + 0.6
            land2 = land1 + Feel.landings
            still = land2 + Self.lag + Feel.home + 0.8
            cRing = Self.ring(poses[0])
            smileRing = Self.ring(poses[7])

            // The face is set on the smile: the eyes centred between its ends, the drawn paths moved to meet them, all of
            // the way at the eye, half at the top and none at the yellow end.
            let lips = poses[7].points, a = lips[0], b = lips[n], along = simd_normalize(b - a), up = SIMD2(along.y, -along.x)
            let center = (a + b) / 2 + up * Feel.eyeHeight, tilt = atan2(along.y, along.x) - Feel.eyeTilt * .pi / 180
            let leaves = [Self.throwAt + Feel.between, Self.throwAt], returns = [leave, min(land2 - 0.6, leave + 0.09)], lands = [land1, land2]
            paths = [1.0, -1.0].enumerated().map { i, side in
                let apart = SIMD2<Double>(cos(tilt), sin(tilt)) * (side * Feel.eyeGap / 2)
                let rest = center + apart, d = rest - Self.out[i][2].at
                let back = zip(Self.back[i], [1, 0.5, 0]).map { $0.moved(d * $1) }
                return Way(rest: rest, low: back[0].at, out: WinkPath(zip(Self.out[i], [0, 0.5, 1]).map { $0.moved(d * $1) }, drift: 40),
                           back: WinkPath(back, drift: 12), leaves: leaves[i], returns: returns[i], lands: lands[i])
            }

            func when(_ q: Double) -> Double {
                var a = 0.0, b = Self.swing
                for _ in 0..<30 { let m = (a + b) / 2; if Self.swing * Self.warp(m / Self.swing) < q { a = m } else { b = m } }
                return a
            }
            wait = max(0, 3 * Feel.step + 0.06 - when(Self.throwAt))
            squeezed = wait + when(5.0 / 6)
            end = still + wait
            cuts = [snap(0, from: { self.line($0).tip }), snap(1, from: { self.eye(0, $0).at })]
        }

        // MARK: Time

        /// Slower into the swing and out of it, and as long in all.
        private static func warp(_ u: Double) -> Double { u - Feel.ease * 0.15 * sin(2 * .pi * u) * pow(sin(.pi * u), 2) }

        static func hermite(_ p0: Double, _ v0: Double, _ p1: Double, _ v1: Double, _ h: Double, _ u: Double) -> Double {
            let a = u * u, b = a * u
            return p0 * (2 * b - 3 * a + 1) + v0 * h * (b - 2 * a + u) + p1 * (3 * a - 2 * b) + v1 * h * (b - a)
        }
        static func spring(_ x0: Double, _ v0: Double, _ x1: Double, _ t: Double, _ hz: Double, _ damping: Double) -> Double {
            let w = 2 * .pi * hz, wd = w * (1 - damping * damping).squareRoot(), a = x0 - x1, b = (v0 + damping * w * a) / wd
            return x1 + exp(-damping * w * t) * (a * cos(wd * t) + b * sin(wd * t))
        }

        // MARK: The line

        /// How far behind the push reaches the blue end.
        private static let lag = 0.09

        func line(_ t: Double) -> WinkLine {
            var p = body(t)
            // It gives under each throw.
            func kick(_ s: Double) -> Double { s <= 0 ? 0 : Feel.impulse * exp(-8 * s) * sin(2 * .pi * 2.6 * s) }
            let k = kick(t - Self.throwAt) + kick(t - Self.throwAt - Feel.between)
            p.v[1] += 2 * k
            p.v[2] += 8 * k
            return p
        }

        private func body(_ t: Double) -> WinkLine {
            if t < Self.swing { return through(t) }
            if t < leave {
                let s = t - Self.swing, fade = WelcomeEase.inOut((leave - t) / 0.25), n = keys.count, gap = times[n - 1] - times[n - 2]
                var v = smile.v
                for i in v.indices {
                    let speed = 0.5 * Feel.bounce * (keys[n - 1].v[i] - keys[n - 2].v[i]) / gap
                    v[i] += (Self.spring(v[i], speed, v[i], s, 2.7 * Feel.settle, 0.42) - v[i]) * fade
                }
                return WinkLine(v: v)
            }
            return home(t)
        }

        /// A smooth curve through the drawn lines, still at the start.
        private func through(_ t: Double) -> WinkLine {
            guard t > 0 else { return keys[0] }
            let n = keys.count
            var i = 0
            while i < n - 2, times[i + 1] < t { i += 1 }
            let h = times[i + 1] - times[i], u = (t - times[i]) / h
            func slope(_ j: Int, _ k: Int) -> Double { (keys[j + 1].v[k] - keys[j].v[k]) / (times[j + 1] - times[j]) }
            func speed(_ j: Int, _ k: Int) -> Double {
                if j == 0 { return 0 }
                if j == n - 1 { return 0.5 * Feel.bounce * slope(j - 1, k) }
                let after = times[j + 1] - times[j], before = times[j] - times[j - 1]
                return (slope(j - 1, k) * after + slope(j, k) * before) / (after + before)
            }
            return WinkLine(v: keys[0].v.indices.map { k in Self.hermite(keys[i].v[k], speed(i, k), keys[i + 1].v[k], speed(i + 1, k), h, u) })
        }

        /// The way back: two knocks, both along the C's own ring, so nothing swings out of it. The yellow end keeps still
        /// until the first eye lands, and that sends it home while the blue end only begins to move. The second drives it a
        /// little further in, runs through the body, and takes the blue end home.
        private func home(_ t: Double) -> WinkLine {
            let fade = WelcomeEase.inOut((still - t) / 0.3), hit = 0.95 + 0.45 * Feel.push
            func knocked(_ s: Double, from p: Double, in d: Double, leaving: Double) -> Double {
                let v = leaving * Feel.bounce * (1 - p) / d
                if s < d { return Self.hermite(p, hit * (1 - p) / d, 1, v, d, s / d) }
                return 1 + (Self.spring(1, v, 1, s - d, 2.6 * Feel.settle, 0.42) - 1) * fade
            }
            func yellowHome(_ t: Double) -> Double { t < land1 ? 0 : knocked(t - land1, from: 0, in: min(Feel.landings, 0.42), leaving: 0.4) }
            func yellow(_ t: Double) -> Double {
                let s = t - land2
                return yellowHome(t) + (s <= 0 ? 0 : Feel.dock * 2.5 * exp(-7 * s) * sin(9.5 * s) * fade)
            }
            func blue(_ t: Double) -> Double {
                if t < land1 { return 0 }
                if t < land2 { return 0.36 * 2 * WelcomeEase.inOut((t - land1) / (land2 - land1) * 0.5) }
                return knocked(t - land2, from: 0.36, in: Feel.home, leaving: 0.75)
            }
            let n = WinkLine.steps, round = yellowHome(t - 0.02)
            let p = (0...n).map { i -> SIMD2<Double> in
                let u = Double(i) / Double(n), k = WelcomeEase.mix(blue(t - Self.lag * (1 - u)), yellow(t - Self.lag * 0.6 * (1 - u)), u)
                let a = WelcomeEase.mix(smileRing[i].angle, cRing[i].angle, k), r = WelcomeEase.mix(smileRing[i].radius, cRing[i].radius, round)
                return Self.middle + SIMD2<Double>(cos(a), sin(a)) * r
            }
            return Self.even(p)
        }

        /// The line as distance and angle round the middle of the C.
        private static func ring(_ line: WinkLine) -> [(radius: Double, angle: Double)] {
            var last: Double?
            return line.points.reversed().map { p in
                let d = p - middle
                var a = atan2(d.y, d.x)
                if let l = last { while a < l - .pi { a += 2 * .pi } }
                last = a
                return (simd_length(d), a)
            }.reversed()
        }

        /// A curve walked again in even steps.
        private static func even(_ p: [SIMD2<Double>]) -> WinkLine {
            let n = WinkLine.steps
            var run = [0.0]
            for i in 0..<n { run.append(run[i] + distance(p[i], p[i + 1])) }
            var at = 0
            let e = (0...n).map { i -> SIMD2<Double> in
                let d = run[n] * Double(i) / Double(n)
                while at < n - 1, run[at + 1] < d { at += 1 }
                return p[at] + (p[at + 1] - p[at]) * ((d - run[at]) / (run[at + 1] - run[at]))
            }
            return WinkLine(v: [run[n], p[n].x, p[n].y] + (0..<n).map { atan2(e[$0 + 1].y - e[$0].y, e[$0 + 1].x - e[$0].x) })
        }

        // MARK: The colours

        /// The way back, from yellow to blue: the first landing squeezes yellow, and then the others if there is
        /// need; the second opens them in the same order, each driving the rest along. The line's length says how far it is.
        private func pack(_ t: Double, _ length: Double) -> (colours: [Double], swell: [Double]) {
            let whole = c.length, want = length / whole, open = smile.length / whole, low = min(open, 1 - Feel.crush)
            // It opens once the line is as long as the smile was, all four being as they were in it by then.
            let opening = t >= land2 && want >= open, to = opening ? 1 : low
            func at(_ x: Double) -> [Double] { (0..<4).map { WelcomeEase.mix(open, to, CraWink.turn(x, 3 - $0)) } }
            var a = -CraWink.soft, b = 4 + CraWink.soft
            for _ in 0..<30 { let m = (a + b) / 2; if (CraWink.total(at(m)) < want) == opening { a = m } else { b = m } }
            let x = (a + b) / 2, colours = at(x)
            let swell = (0..<4).map { i -> Double in let p = CraWink.turn(x, 3 - i); return 0.512 * abs(to - open) * p * (1 - p) }
            return (colours, swell)
        }

        /// The way in, from blue to yellow. `left` is how much of the line is still there: the blue end slides along it.
        private func squeeze(_ real: Double, _ length: Double) -> (colours: [Double], swell: [Double], ball: Double, left: Double) {
            // One even run, gentle only where it starts and ends.
            let time = min(squeezed, 4.3 * Feel.step), u = WelcomeEase.clamp((real - squeezed + time) / time), k = 0.22
            let run = (u < k ? u * u / (2 * k) : u > 1 - k ? 1 - k - (1 - u) * (1 - u) / (2 * k) : u - k / 2) / (1 - k)
            let x = WelcomeEase.mix(-CraWink.soft, 4 + CraWink.soft, run), p = (0..<4).map { CraWink.turn(x, $0) }
            // Blue is squeezed right up, and opens again with the smile.
            let tight = [max(Feel.crushBlue, Feel.crush), Feel.crush, Feel.crush, Feel.crush], open = WelcomeEase.inOut((real - squeezed) / 0.42)
            let colours = zip(tight, p).map { 1 - WelcomeEase.mix($0, Feel.crush, open) * $1 }
            var swell = p.map { 0.64 * Feel.crush * $0 * (1 - $0) }
            swell[3] = 0
            let whole = c.length, all = CraWink.total(tight.map { 1 - $0 })
            var left = CraWink.total(colours) * whole / length
            if real >= squeezed { left = WelcomeEase.mix(all * whole / keys[5].length, 1, WelcomeEase.inOut((real - squeezed) / 0.3)) }
            let ball = p[0] * (1 - open) * WelcomeEase.clamp((Feel.crushBlue - 0.6) / 0.3)
            return (colours, swell, ball, min(1, left))
        }

        // MARK: The eyes

        /// How far an eye has got from what it came off, 0 to 1: by distance, or by time when it stays close.
        private func gone(_ d: Double, _ t: Double, _ i: Int) -> Double {
            let r = Self.r, far = WelcomeEase.clamp((d - 0.3 * r) / (0.75 * r + Feel.stretch))
            return 1 - (1 - far) * (1 - pow(WelcomeEase.clamp((t - paths[i].leaves) / Feel.hangs), 3))
        }
        private static let snaps = 0.93
        private func snap(_ i: Int, from: (Double) -> SIMD2<Double>) -> Double {
            let out = paths[i].leaves
            var t = out
            while t < out + Feel.flight {
                if gone(distance(eye(i, t).at, from(t)), t, i) > Self.snaps { return t }
                t += 1.0 / 480
            }
            return out + Feel.flight
        }

        private typealias Round = (at: SIMD2<Double>, long: Double, short: Double)

        /// An eye, 0 the right and 1 the left: inside the yellow end, thrown to its place, still, and back.
        private func eye(_ i: Int, _ t: Double) -> Round {
            let way = paths[i], r = Self.r, big = Feel.eyeRadius, mix = WelcomeEase.mix, ease = WelcomeEase.inOut
            if t < way.leaves { return (line(t).tip, r, r) }
            let landed = way.leaves + Feel.flight
            if t < leave {
                // The path starts wherever the yellow end is as it lets go.
                let off = line(way.leaves).tip - way.out.points[0]
                func fly(_ u: Double) -> SIMD2<Double> { way.out.at(u) + off * pow(1 - u, 3) }
                if t < landed {
                    let v = (t - way.leaves) / Feel.flight, hold = max(-0.6, min(1, (Feel.hangs - 0.22) / 0.2)) * 0.9
                    let q = ease((v - 0.45) / 0.55), size = mix(r, big, q)
                    return (fly(v - hold * v * pow(1 - v, 3)), size, size)
                }
                // It settles on a spring.
                let v = (way.rest - fly(0.98)) / (0.02 * Feel.flight) * 0.62 * Feel.bounce, s = t - landed, still = ease((t - leave + 0.2) / 0.2)
                func settle(_ x: Double, _ v: Double) -> Double {
                    mix(Self.spring(x, v, x, s, 2.9 * Feel.settle, max(0.16, 0.62 - 0.24 * Feel.bounce)), x, still)
                }
                return (SIMD2(settle(way.rest.x, v.x), settle(way.rest.y, v.y)), big, big)
            }
            // Back: it crouches, jumps to gather speed, and drops into the yellow end.
            let crouch = 0.17, jump = way.returns + crouch, wide = big * 1.05, flat = big * 0.78
            if t < way.returns { return (way.rest, big, big) }
            if t < jump {
                let q = ease((t - way.returns) / crouch)
                return (way.rest + (way.low - way.rest) * q, mix(big, wide, q), mix(big, flat, q))
            }
            let tip = line(max(t, way.lands)).tip
            guard t < way.lands else { return (tip, r, r) }
            let u = (t - jump) / (way.lands - jump), q = ease(u * 1.3), p = way.back.at(u), z = way.back.points[way.back.points.count - 1]
            let ground = mix(way.low.y, z.y, u), m = u * u * u
            return (SIMD2(p.x + (tip.x - z.x) * m, ground + (p.y - ground) * Feel.hop + (tip.y - z.y) * m), mix(wide, r, q), mix(flat, r, q))
        }

        /// 1 with the right eye shut; a little below 0 as it opens wide after.
        private func shut(_ t: Double) -> Double {
            let w = Feel.wink
            func q(_ a: Double, _ b: Double) -> Double { WelcomeEase.inOut((t - winkAt - a * w) / ((b - a) * w)) }
            return q(0, 0.36) - q(0.56, 1) - 0.22 * sin(.pi * WelcomeEase.clamp((t - winkAt - w * 0.94) / 0.3))
        }

        private func moving(_ i: Int, _ t: Double, tip: SIMD2<Double>) -> Eye {
            let e = eye(i, t), d = 0.004, v = (eye(i, t + d).at - eye(i, t - d).at) / (2 * d), speed = simd_length(v), ease = WelcomeEase.inOut
            var out = Eye(at: e.at, long: e.long, short: e.short, lean: 0)
            // Stretched by its speed, but round near the yellow end. The second one stays round all the way out.
            if i == 1 || t >= leave {
                out.stretch = min(0.16, speed / 3600) * ease((t - 0.42) / 0.06) * ease((land2 - t) / 0.06) * ease((distance(e.at, tip) - 45) / 35)
            }
            out.heading = speed > 1 ? atan2(v.y, v.x) : 0
            if t < leave {
                out.stretch *= i == 1 ? ease((t - cuts[1]) / 0.12) : 1
                out.turned = ease((t - cuts[i]) / (Feel.flight * 0.4))
            } else {
                out.turned = 1 - ease((t - paths[i].lands + 0.36) / 0.27)
            }
            return out
        }

        // MARK: All of it

        func frame(_ real: Double) -> Frame {
            let s = max(0, real - wait), t = s < Self.swing ? Self.swing * Self.warp(s / Self.swing) : s
            let now = line(t), points = now.points, n = WinkLine.steps, ease = WelcomeEase.inOut, r = Self.r
            var colours: [Double], swell: [Double], left = 1.0, blueBall = 0.0
            // Compared before the swing's own easing, which is over by then.
            if real - wait >= leave { (colours, swell) = pack(real - wait, now.length) } else { (colours, swell, blueBall, left) = squeeze(real, now.length) }
            let keep = left * now.length, all = CraWink.total(colours)
            // The blue end has slid along the line: what is behind it is gone.
            let ln = left >= 1 ? points : (0...n).map { i -> SIMD2<Double> in
                let z = (1 - left) * Double(n) + left * Double(i), j = min(n - 1, Int(z))
                return points[j] + (points[j + 1] - points[j]) * (z - Double(j))
            }
            colours = colours.map { $0 / all * keep / c.length }
            let tip = ln[n]
            var f = Frame(line: ln, length: keep, colours: colours, swell: swell, blueBall: blueBall,
                          left: moving(1, t, tip: tip), right: moving(0, t, tip: tip), landing: t >= leave)
            let w = shut(t)
            f.right.short = WelcomeEase.mix(f.right.short, 3, max(0, w)) * (1 + 0.3 * max(0, -w))
            f.right.lean = Feel.lean * .pi / 180 * WelcomeEase.clamp(4 * max(0, w))
            if t < leave { drops(&f, t, tip, r, ease) }
            f.apart = distance(f.left.at, f.right.at) > 0.5
            return f
        }

        /// The yellow end gathers before each drop, a neck stretches behind it and snaps, and the end shakes a little.
        private func drops(_ f: inout Frame, _ t: Double, _ tip: SIMD2<Double>, _ r: Double, _ ease: (Double) -> Double) {
            var gather = 0.0, shake = 0.0
            for i in 0..<2 {
                let out = paths[i].leaves, since = t - cuts[i]
                let swells = ease((t - out + 0.13) / 0.13), empties = ease((t - out) / max(0.05, cuts[i] - out))
                gather = max(gather, 0.17 * swells * (1 - empties))
                if since >= 0 { shake -= 0.13 * exp(-11 * since) * sin(2 * .pi * 4 * since) }
            }
            f.gather = gather + shake
            // Each eye buds small, fills through its neck, and takes in its own tail once it is free. The left one hangs on
            // the right one, which is still in the yellow end when it goes: they part like cells.
            let from = [tip, f.right.at], at = [f.right.at, f.left.at]
            func parted(_ i: Int) -> Double { gone(distance(from[i], at[i]), t, i) / Self.snaps }
            for i in 0..<2 where t >= paths[i].leaves {
                let filled = t < cuts[i] ? 0.55 * pow(parted(i), 2) : WelcomeEase.mix(0.55, 1, ease((t - cuts[i]) / 0.2))
                let size = 1 - Feel.bud * ease((t - paths[i].leaves) / min(0.07, Feel.hangs * 0.35)) * (1 - filled)
                if i == 0 { f.right.long *= size; f.right.short *= size } else { f.left.long *= size; f.left.short *= size }
            }
            let radii = [r * (1 + f.gather), f.right.radius, f.left.radius]
            for i in 0..<2 where t >= paths[i].leaves {
                let ends: (Neck.End, Neck.End) = i == 0 ? (.tip, .right) : (.right, .left)
                if t < cuts[i] {
                    f.necks.append(Neck(from: ends.0, to: ends.1, thick: 0.92 * min(radii[i], radii[i + 1]) * (1 - pow(parted(i), 1.7))))
                } else {
                    let tail = 1 - ease((t - cuts[i]) / 0.15)
                    if tail > 0 { f.necks.append(Neck(from: ends.0, to: ends.1, thick: 0, tail: tail)) }
                }
            }
        }
    }
}
