import CraCore
import SwiftUI

/// Cra's C, `t` seconds into its wink; a plain C before and after. `.outline` is the opening's look, white lines with the
/// ground showing through; `.colour` is the brand mark (brand/cra-segments.svg). With Reduce Motion it stays a C.
struct CraWinkMark: View {
    enum Look { case outline, colour }
    var t: Double = 0
    var look: Look = .outline
    var size: CGFloat = WelcomeMetrics.markSize
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        Canvas { ctx, canvas in
            // The face is wider than the C, so the canvas is larger than the mark.
            let k = size / CraMarkShape.box, frame = still ? CraWink.rest : CraWink.frame(at: t)
            ctx.translateBy(x: canvas.width / 2, y: canvas.height / 2)
            ctx.scaleBy(x: k, y: k)
            ctx.translateBy(x: -CraMarkShape.center.x, y: -CraMarkShape.center.y)
            ctx.drawLayer { layer in
                switch look {
                case .outline: Self.outline(.white, in: &layer) { s, grown in CraMarkShape.pieces(s, of: frame, grown: grown).map(\.path) }
                case .colour: Self.colour(frame, in: &layer)
                }
            }
        }
        .frame(width: size * 1.5, height: size * 1.5)
        .padding(-size * 0.25)
        .accessibilityElement()
        .accessibilityLabel("Cra")
    }

    /// Each segment as a shape with a smaller one cut out of it, so it also clears what it lies over.
    static func outline(_ color: Color, in layer: inout GraphicsContext, pieces: (CraMarkShape.Segment, CGFloat) -> [CGPath]) {
        for s in CraMarkShape.Segment.allCases {
            for (mode, grown) in [(GraphicsContext.BlendMode.normal, CraMarkShape.halfLine), (.destinationOut, -CraMarkShape.halfLine)] {
                layer.blendMode = mode
                for p in pieces(s, grown) { layer.fill(Path(p), with: .color(color)) }
            }
        }
    }

    private static func colour(_ frame: CraWink.Frame, in layer: inout GraphicsContext) {
        let edge = StrokeStyle(lineWidth: 2 * CraMarkShape.edge, lineCap: .round, lineJoin: .round)
        let parts = CraMarkShape.Segment.allCases.map { ($0, CraMarkShape.pieces($0, of: frame)) }
        for p in parts.flatMap(\.1) {
            layer.fill(Path(p.path), with: .color(.white))
            layer.stroke(Path(p.path), with: .color(.white), style: edge)
        }
        layer.blendMode = .multiply
        layer.opacity = 0.92
        for (s, pieces) in parts {
            // One layer each, so an eye still on its segment doesn't darken it.
            layer.drawLayer { own in
                for p in pieces { own.fill(Path(p.path), with: .color(p.eye.map(turning) ?? Color(hex: s.hex))) }
            }
        }
    }

    /// An eye's colour on its way from yellow.
    private static func turning(_ p: Double) -> Color {
        Color(hex: CraMarkShape.Segment.yellow.hex).mixed(with: Color(hex: CraMarkShape.eyeHex), p)
    }
}

private extension Color {
    /// `Color.mix` needs macOS 15.
    func mixed(with other: Color, _ p: Double) -> Color {
        guard let a = NSColor(self).usingColorSpace(.sRGB), let b = NSColor(other).usingColorSpace(.sRGB) else { return self }
        func m(_ k: KeyPath<NSColor, CGFloat>) -> Double { WelcomeEase.mix(a[keyPath: k], b[keyPath: k], p) }
        return Color(.sRGB, red: m(\.redComponent), green: m(\.greenComponent), blue: m(\.blueComponent))
    }
}
