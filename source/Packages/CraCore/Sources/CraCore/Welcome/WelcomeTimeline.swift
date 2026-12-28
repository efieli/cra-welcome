import CoreGraphics
import Foundation

// The first launch's welcome, as numbers: when each part comes in. No views and no clock, so every frame can be tested
// (WelcomeTimelineTests) and rendered to a video. The C's own motion is in CraWink.
//
// The beats are timed on a 60 fps recording of Arc 1.124.0's own first launch: a blob over the dimmed desktop grows
// into the window, the logo sharpens, moves and goes, the line comes in letter by letter, then the arrow button.

/// Easing and keyframes shared by the welcome's parts.
public enum WelcomeEase {
    public static func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
    /// How far `t` is into `r`, 0 to 1, before any easing.
    public static func part(_ t: Double, _ r: ClosedRange<Double>) -> Double {
        clamp((t - r.lowerBound) / (r.upperBound - r.lowerBound))
    }
    public static func inOut(_ x: Double) -> Double { let x = clamp(x); return x * x * x * (x * (6 * x - 15) + 10) }
    public static func out(_ x: Double) -> Double { 1 - pow(1 - clamp(x), 3) }
    /// Goes a little past 1 and comes back.
    public static func back(_ x: Double) -> Double {
        let x = clamp(x) - 1, s = 1.4
        return 1 + x * x * ((s + 1) * x + s)
    }
    public static func mix(_ a: Double, _ b: Double, _ p: Double) -> Double { a + (b - a) * p }

    /// The value at `t` of eased keyframes sorted by time.
    public static func keys(_ t: Double, _ k: [(t: Double, v: Double)]) -> Double {
        guard let first = k.first, let last = k.last else { return 0 }
        if t <= first.t { return first.v }
        for (a, b) in zip(k, k.dropFirst()) where t < b.t { return mix(a.v, b.v, inOut((t - a.t) / (b.t - a.t))) }
        return last.v
    }
}

/// The opening, from the desktop dimming to the arrow button. Seconds from its start.
public enum WelcomeOpening {
    public enum Beat {
        public static let dim = 0.0...1.0
        public static let blob = 0.15...1.5
        /// The blob grows into the window.
        public static let grow = 3.5...4.8
        /// The real window takes over from the overlay, already looking the same: it fades in over it.
        public static let handOver = 4.85
        public static let handedOver = 5.2
        public static let undim = 4.85...5.6
        public static let markIn = 4.85...5.45
        public static let wink = 5.15
        public static let markOut = 9.45...10.0
        public static let title = 9.95
        public static let letter = 0.55
        public static let letterStagger = 0.035
        public static let button = 11.85...12.55
    }
    public static let length: Double = 12.55

    public struct Mark: Equatable, Sendable {
        public var opacity, blur, y: Double
        /// Seconds into the wink.
        public var wink: Double
    }

    /// The C: comes up out of a blur, winks, and goes up into one.
    public static func mark(at t: Double) -> Mark {
        let i = WelcomeEase.out(WelcomeEase.part(t, Beat.markIn)), o = WelcomeEase.inOut(WelcomeEase.part(t, Beat.markOut))
        return Mark(opacity: i * (1 - o), blur: 14 * (1 - i) + 12 * o, y: 46 * (1 - i) - 34 * o,
                    wink: t - Beat.wink)
    }

    public struct Letter: Equatable, Sendable { public var opacity, blur, y, angle: Double }

    /// One letter of the line, falling into place out of a blur, a little after the one before it.
    public static func letter(_ i: Int, at t: Double) -> Letter {
        let start = Beat.title + Double(i) * Beat.letterStagger
        let p = WelcomeEase.out(WelcomeEase.part(t, start...(start + Beat.letter)))
        return Letter(opacity: p, blur: 9 * (1 - p), y: -16 * (1 - p), angle: -9 * (1 - p))
    }

    public static func button(at t: Double) -> Double { WelcomeEase.out(WelcomeEase.part(t, Beat.button)) }
    public static func dim(at t: Double) -> Double {
        0.55 * WelcomeEase.inOut(WelcomeEase.part(t, Beat.dim)) * (1 - WelcomeEase.inOut(WelcomeEase.part(t, Beat.undim)))
    }
    /// Leaves gently, is quickest early on and takes its time to settle.
    public static func grown(at t: Double) -> Double { WelcomeEase.inOut(1 - pow(1 - WelcomeEase.part(t, Beat.grow), 1.6)) }

    /// The blob's outline around (0, 0): a wandering round that grows into a `size` rectangle with the window's `corner`.
    /// It is a rounded rectangle all the way, so it never has a corner to lose; only its wander fades.
    public static func outline(at t: Double, size: CGSize, corner: Double) -> [CGPoint] {
        let grown = grown(at: t), start = 210 * WelcomeEase.out(WelcomeEase.part(t, Beat.blob))
        let hw = WelcomeEase.mix(start, size.width / 2, grown), hh = WelcomeEase.mix(start, size.height / 2, grown)
        let r = WelcomeEase.mix(min(hw, hh), corner, pow(grown, 1.5)), wander = pow(1 - grown, 2)
        var points: [CGPoint] = []
        func put(_ x: Double, _ y: Double) {
            let a = atan2(y, x), k = 1 + wander * (0.16 * sin(2 * a + t * 1.1) + 0.09 * sin(3 * a - t * 1.5) + 0.04 * sin(5 * a + t * 2.1))
            points.append(CGPoint(x: x * k, y: y * k))
        }
        // Each quarter: its round corner, then the straight side to the next.
        for q in 0..<4 {
            let sx = q == 0 || q == 3 ? 1.0 : -1, sy = q < 2 ? 1.0 : -1, cx = sx * (hw - r), cy = sy * (hh - r)
            for i in 0...48 { let a = (Double(q) + Double(i) / 48) * .pi / 2; put(cx + r * cos(a), cy + r * sin(a)) }
            for i in 1..<24 {
                let p = Double(i) / 24
                if q % 2 == 0 { put(cx * (1 - 2 * p), sy * hh) } else { put(sx * hw, cy * (1 - 2 * p)) }
            }
        }
        return points
    }
    /// How soft the blob's edge is; sharp once it is the window.
    public static func softness(at t: Double) -> Double { 46 * (1 - grown(at: t)) }
}
