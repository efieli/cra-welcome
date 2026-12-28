import CoreGraphics
import simd
import Testing
@testable import CraCore

/// The first launch's welcome: the C's wink and kick, and the opening's beats.
@Suite struct WelcomeTimelineTests {
    /// Every 60th of a second of the wink.
    private var frames: [(t: Double, frame: CraWink.Frame)] {
        stride(from: 0.0, through: CraWink.length, by: 1.0 / 60).map { ($0, CraWink.frame(at: $0)) }
    }
    private func gap(_ a: CraWink.Frame, _ b: CraWink.Frame) -> Double {
        zip(a.line, b.line).map { hypot($0.x - $1.x, $0.y - $1.y) }.max() ?? .infinity
    }

    @Test func itIsAPlainCBeforeAndAfter() {
        for t in [-1, 0, CraWink.length, 60] {
            #expect(gap(CraWink.frame(at: t), CraWink.rest) == 0)
        }
        // It comes to rest by itself: nothing jumps as the wink ends.
        let last = CraWink.frame(at: CraWink.length - 0.001)
        #expect(gap(last, CraWink.rest) < 0.05)
        #expect(last.colours.allSatisfy { abs($0 - 1) < 0.001 } && last.swell.allSatisfy { abs($0) < 0.001 } && !last.apart)
    }

    @Test func theMarkIsTheBrandsOwn() {
        // The end points in brand/cra-segments.svg, and its stroke of 12 with round ends.
        let ends: [(CraMarkShape.Segment, CGPoint, CGPoint)] = [
            (.yellow, CGPoint(x: 23, y: 47.59), CGPoint(x: 43.08, y: 46.18)), (.green, CGPoint(x: 14.04, y: 30.74), CGPoint(x: 24.68, y: 48.44)),
            (.coral, CGPoint(x: 25.26, y: 15.31), CGPoint(x: 14.01, y: 32.63)), (.blue, CGPoint(x: 43.08, y: 17.82), CGPoint(x: 23.55, y: 16.11)),
        ]
        for (s, a, b) in ends {
            let arc = CGMutablePath()
            func angle(_ p: CGPoint) -> CGFloat { atan2(p.y - 32, p.x - 32) }
            arc.addArc(center: CraMarkShape.center, radius: 18, startAngle: angle(a), endAngle: angle(b), clockwise: true)
            let brand = arc.copy(strokingWithWidth: 12, lineCap: .round, lineJoin: .round, miterLimit: 1).boundingBoxOfPath
            let ours = CraMarkShape.pieces(s, of: CraWink.rest)[0].path.boundingBoxOfPath
            // Its round ends follow the line's curve, which moves them by less than half a point.
            for side in [ours.minX - brand.minX, ours.maxX - brand.maxX, ours.minY - brand.minY, ours.maxY - brand.maxY] { #expect(abs(side) < 0.4) }
        }
    }

    @Test func itMovesWithoutAJumpAndStaysInItsBox() {
        let all = frames
        for (a, b) in zip(all, all.dropFirst()) {
            #expect(gap(a.frame, b.frame) < 40, "at \(a.t)")
            #expect(hypot(a.frame.left.at.x - b.frame.left.at.x, a.frame.left.at.y - b.frame.left.at.y) < 40, "at \(a.t)")
        }
        // CraWinkMark draws on a canvas half as large again as the mark.
        let canvas = CGRect(x: -16, y: -16, width: 96, height: 96)
        for (t, f) in all {
            for s in CraMarkShape.Segment.allCases {
                for p in CraMarkShape.pieces(s, of: f, grown: CraMarkShape.halfLine) {
                    #expect(canvas.contains(p.path.boundingBoxOfPath), "at \(t)")
                }
            }
        }
    }

    @Test func thePushRunsFromBlueToYellow() {
        // Each colour is squeezed after the one before it, and blue is a ball while it pushes.
        let way = frames.filter { $0.t < CraWink.Beat.firstEyeOff }
        let half = (0..<4).map { i in way.first { $0.frame.colours[i] < 0.6 }?.t ?? .infinity }
        #expect(half == half.sorted() && half[3] < CraWink.Beat.firstEyeOff)
        #expect((way.map(\.frame.blueBall).max() ?? 0) > 0.95)
    }

    @Test func itWinksOnceAsAWholeFace() {
        let shut = frames.map { $0.frame.right.short < 5 }
        #expect(zip(shut, shut.dropFirst()).filter { !$0 && $1 }.count == 1)
        for (t, f) in frames where f.right.short < 5 {
            #expect(t > CraWink.Beat.winkStarts && t < CraWink.Beat.eyesLeave)
            #expect(f.left.short > 25 && f.right.turned == 1 && f.left.turned == 1)
        }
    }

    @Test func theEyesSitBetweenTheEndsOfTheSmile() {
        let f = CraWink.frame(at: CraWink.Beat.winkStarts - 0.05), a = f.line[0], b = f.line[f.line.count - 1]
        let along = (b - a) / hypot(b.x - a.x, b.y - a.y)
        func from(_ p: SIMD2<Double>, _ e: CraWink.Eye) -> Double { abs((e.at.x - p.x) * along.x + (e.at.y - p.y) * along.y) }
        #expect(abs(from(a, f.left) - from(b, f.right)) < 2)
        #expect(f.left.long == f.left.short && f.right.long == f.right.short)
    }

    @Test func theCWaitsForTheFirstEyeToLand() {
        let still = CraWink.frame(at: CraWink.Beat.eyesLeave + 0.01)
        for (t, f) in frames where t > CraWink.Beat.eyesLeave + 0.01 && t < CraWink.Beat.firstLanding {
            #expect(gap(f, still) < 0.001, "at \(t)")
        }
        // The first landing squeezes yellow; blue, the last, waits for the second.
        let second = CraWink.frame(at: CraWink.Beat.secondLanding)
        #expect(second.colours[3] < 0.4 && abs(second.colours[0] - still.colours[0]) < 0.01)
    }

    @Test func theKickIsAPlainCBeforeAndAfter() {
        for t in [-1, 0, CraKick.length, 60, CraKick.length - 0.001] {
            let f = CraKick.frame(at: t)
            #expect(abs(f.yellow - CraKick.rest.yellow) < 0.001 && abs(f.span - CraKick.rest.span) < 0.001 && f.ball == nil)
            #expect(f.swell.allSatisfy { abs($0) < 0.001 })
        }
        // At rest it is the wink's C, so one can stand in for the other.
        for s in CraMarkShape.Segment.allCases {
            let kick = CraMarkShape.pieces(s, of: CraKick.rest)[0].boundingBoxOfPath, wink = CraMarkShape.pieces(s, of: CraWink.rest)[0].path.boundingBoxOfPath
            #expect(abs(kick.minX - wink.minX) < 0.2 && abs(kick.maxX - wink.maxX) < 0.2 && abs(kick.minY - wink.minY) < 0.2 && abs(kick.maxY - wink.maxY) < 0.2)
        }
    }

    @Test func theBallFliesOverTheCAndStaysInItsBox() {
        let step = 1.0 / 240, flight = stride(from: CraKick.kicks + step, to: CraKick.lands, by: step).map { CraKick.frame(at: $0) }
        #expect(flight.allSatisfy { $0.ball != nil })
        let at = flight.compactMap { $0.ball?.center }
        #expect(at.first!.x > 42 && at.last!.x < 22 && at.map(\.y).min()! < 0)
        #expect(zip(at, at.dropFirst()).allSatisfy { hypot($0.x - $1.x, $0.y - $1.y) < 3 })
        // `CraKickMark`'s canvas is 1.5 by 2.2 marks, round the middle.
        let box = CGRect(x: -16, y: -38.4, width: 96, height: 140.8)
        for f in flight { for s in CraMarkShape.Segment.allCases { for p in CraMarkShape.pieces(s, of: f, grown: CraMarkShape.halfLine) {
            #expect(box.contains(p.boundingBoxOfPath))
        } } }
    }

    @Test func theBlobEndsAsTheWindow() {
        let size = CGSize(width: 1280, height: 800), end = WelcomeOpening.outline(at: WelcomeOpening.Beat.grow.upperBound, size: size, corner: 12)
        #expect(abs((end.map(\.x).max() ?? 0) - 640) < 1)
        #expect(abs((end.map(\.y).max() ?? 0) - 400) < 1)
        #expect(WelcomeOpening.softness(at: WelcomeOpening.Beat.handOver) == 0)
        #expect(WelcomeOpening.outline(at: 0, size: size, corner: 12).allSatisfy { $0.x.isFinite && $0.y.isFinite })
        // It only ever gets wider on the way, and by no more in a frame than the eye follows.
        let widths = stride(from: WelcomeOpening.Beat.grow.lowerBound + 0.3, through: WelcomeOpening.Beat.grow.upperBound, by: 1.0 / 60).map {
            WelcomeOpening.outline(at: $0, size: size, corner: 12).map(\.x).max() ?? 0
        }
        #expect(zip(widths, widths.dropFirst()).allSatisfy { $1 - $0 > -0.5 && $1 - $0 < 20 })
    }

    @Test func eachPartWaitsForTheOneBefore() {
        // The mark is gone before the line comes in, and the line is whole before the button.
        #expect(WelcomeOpening.letter(0, at: WelcomeOpening.Beat.title).opacity == 0)
        #expect(WelcomeOpening.mark(at: WelcomeOpening.Beat.markOut.upperBound).opacity == 0)
        #expect(WelcomeOpening.Beat.wink + CraWink.length < WelcomeOpening.Beat.markOut.lowerBound)
        #expect(WelcomeOpening.letter(37, at: WelcomeOpening.Beat.button.lowerBound).opacity == 1)
        #expect(WelcomeOpening.button(at: WelcomeOpening.length) == 1)
        #expect(WelcomeOpening.dim(at: 0) == 0 && WelcomeOpening.dim(at: WelcomeOpening.length) == 0)
    }
}
