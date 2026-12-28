import CraCore
import SwiftUI

/// Cra's C, `t` seconds into its kick, as an outline in one colour with the ground showing through; a plain C before and
/// after. With Reduce Motion it stays a C.
struct CraKickMark: View {
    var t: Double = 0
    var color: Color
    var size: CGFloat = WelcomeMetrics.markSize
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        Canvas { ctx, canvas in
            // The ball flies above the C, so the canvas is taller than the mark, evenly to keep the C in its middle.
            let k = size / CraMarkShape.box, frame = still ? CraKick.rest : CraKick.frame(at: t)
            ctx.translateBy(x: canvas.width / 2, y: canvas.height / 2)
            ctx.scaleBy(x: k, y: k)
            ctx.translateBy(x: -CraMarkShape.center.x, y: -CraMarkShape.center.y)
            ctx.drawLayer { layer in
                CraWinkMark.outline(color, in: &layer) { s, grown in CraMarkShape.pieces(s, of: frame, grown: grown) }
            }
        }
        .frame(width: size * 1.5, height: size * 2.2)
        .padding(.horizontal, -size * 0.25).padding(.vertical, -size * 0.6)
        .accessibilityElement()
        .accessibilityLabel("Cra")
    }
}
