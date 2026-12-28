import AppKit
import CraCore
import SwiftUI

/// The opening inside the window's bounds: the C winks, the line comes in, then the arrow button.
struct WelcomeOpeningView: View {
    let t: Double
    let palette: WelcomePalette
    let next: () -> Void

    /// The ground darkens behind the mark, as Arc's does, so the white lines carry.
    static func shade(at t: Double) -> WelcomeGlow {
        WelcomeGlow(color: Color(hex: "#1a1fb8"), strength: 0.55 * WelcomeOpening.mark(at: t).opacity, radius: 420)
    }

    static var line: String { L10n.tr("Someone had to bring it back.") }

    var body: some View {
        let mark = WelcomeOpening.mark(at: t), button = WelcomeOpening.button(at: t)
        ZStack {
            CraWinkMark(t: mark.wink)
                .blur(radius: mark.blur)
                .opacity(mark.opacity)
                .offset(y: mark.y)
            VStack(spacing: 26) {
                WelcomeLine(text: Self.line, t: t)
                Button(action: next) {
                    Image(systemName: "arrow.right")
                        .font(.system(size: WelcomeMetrics.TypeSize.row, weight: .semibold))
                        .foregroundStyle(Color(hex: "#2d34d8"))
                        .frame(width: 68, height: 40)
                        .background(RoundedRectangle(cornerRadius: WelcomeMetrics.buttonCorner).fill(.white.opacity(0.86)))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.defaultAction)
                .disabled(button < 0.5)
                .accessibilityLabel(L10n.tr("Continue"))
                .blur(radius: 8 * (1 - button))
                .opacity(button)
                .offset(y: 30 * (1 - button))
            }
        }
        .frame(width: WelcomeMetrics.window.width, height: WelcomeMetrics.window.height)
    }
}

private struct WelcomeLine: View {
    let text: String
    let t: Double
    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(text.enumerated()), id: \.offset) { i, ch in
                let l = WelcomeOpening.letter(i, at: t)
                Text(String(ch))
                    .blur(radius: l.blur)
                    .opacity(l.opacity)
                    .rotationEffect(.degrees(l.angle), anchor: .bottomLeading)
                    .offset(y: l.y)
            }
        }
        .font(.system(size: WelcomeMetrics.TypeSize.hero, weight: .heavy))
        .tracking(-1.6)
        .foregroundStyle(.white)
        .accessibilityElement()
        .accessibilityLabel(text)
    }
}

/// What covers the desktop until the window is there: it dims, and the blob floats and grows into the window's place.
struct WelcomeOverlayView: View {
    let t: Double
    let palette: WelcomePalette
    /// Where the window will be, in this view.
    let window: CGRect
    let scale: CGFloat
    var body: some View {
        // Still from the moment the real window takes over: two moving grounds at once are too much to keep at full rate.
        let blob = min(t, WelcomeOpening.Beat.handOver)
        ZStack(alignment: .topLeading) {
            Color.black.opacity(WelcomeOpening.dim(at: t))
            if t < WelcomeOpening.Beat.handedOver + 0.1 {
                // Lighter while it floats, as a lamp in the dark.
                WelcomeBackdrop(palette: palette, t: blob, glow: WelcomeGlow(color: Color(hex: "#7cc4ff"), strength: 0.85 * (1 - WelcomeOpening.grown(at: blob)),
                                                                          center: .init(x: 0.54, y: 0.46), radius: 230))
                    .frame(width: WelcomeMetrics.window.width, height: WelcomeMetrics.window.height)
                    .mask { BlobMask(t: blob) }
                    .opacity(WelcomeEase.inOut(WelcomeEase.part(t, WelcomeOpening.Beat.blob)))
                    .scaleEffect(scale, anchor: .topLeading)
                    .offset(x: window.minX, y: window.minY)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct BlobMask: View {
    let t: Double
    var body: some View {
        let size = WelcomeMetrics.window
        Path { p in
            p.addLines(WelcomeOpening.outline(at: t, size: size, corner: WelcomeMetrics.windowCorner)
                .map { CGPoint(x: $0.x + size.width / 2, y: $0.y + size.height / 2) })
            p.closeSubpath()
        }
        .blur(radius: WelcomeOpening.softness(at: t))
    }
}
