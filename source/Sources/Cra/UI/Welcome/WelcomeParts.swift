import AppKit
import CraCore
import SwiftUI

/// The welcome's sizes, measured on Arc 1.124.0's first launch window (1280 × 800 pt).
enum WelcomeMetrics {
    static let window = CGSize(width: 1280, height: 800)
    /// The system's own, for the blob to end as.
    static var windowCorner: CGFloat { if #available(macOS 26, *) { 16 } else { 10 } }
    /// The floating card. Arc's is 966 × 547; this one is the import window's size, so Cra's own import steps fit in it.
    static let card = CGSize(width: 928, height: 544)
    static let cardCorner: CGFloat = 24
    static let column: CGFloat = 344
    static let inset: CGFloat = 48
    static let markSize: CGFloat = 164
    static let buttonHeight: CGFloat = 40
    static let buttonCorner: CGFloat = 8
    static let rowCorner: CGFloat = 12
    static let tileCorner: CGFloat = 14
    static let browserCorner: CGFloat = 10
    static let badgeCorner: CGFloat = 5
    static let pickerCorner: CGFloat = 18

    enum TypeSize {
        static let hero: CGFloat = 60
        static let title: CGFloat = 34
        static let hello: CGFloat = 32
        static let row: CGFloat = 15
        static let body: CGFloat = 14
        static let small: CGFloat = 12
        static let mini: CGFloat = 11
        static let glyph: CGFloat = 18
        static let bigGlyph: CGFloat = 28
    }
    enum Time {
        static let page: Double = 0.45
        static let split: Double = 0.85
        /// How long after "No account" comes in the C begins its kick.
        static let kick: Double = 0.9
        /// From a click on an animated C to its first move: enough for its sound to start with it.
        static let replay: Double = 0.1
        static let theme: Double = 0.6
        static let tap: Double = 0.16
        /// The opening's music going quiet once the setup begins.
        static let hush: Double = 2.5
        /// How long without a letter counts as done typing.
        static let typed: Double = 1.2
        /// How long the first steps stay on each of the four; Arc's clips are 8.5 s.
        static let lesson: Double = 7
    }
}

/// The colours the welcome is drawn in: the picked theme's, or Cra's blue before one is picked.
struct WelcomePalette: Equatable, Hashable {
    var colors: [String]
    static let cra = WelcomePalette(colors: ["#2f3bf0", "#3f6df5", "#5aa0ff"])

    init(colors: [String]) { self.colors = colors }

    /// The editor's own colours; with none on its pad, those of Cra's colourless theme. One colour alone would be a flat
    /// ground: a lighter neighbour of it gives the lights something to be.
    init(theme: SpaceTheme) {
        let key = theme.key.flatMap { $0.isEmpty ? nil : $0 } ?? theme.colors
        colors = key.count == 1 ? [key[0], Self.neighbour(key[0]), key[0]] : key
    }

    private static func neighbour(_ hex: String) -> String {
        let c = NSColor(Color(hex: hex)).usingColorSpace(.sRGB) ?? .white
        let n = NSColor(hue: (c.hueComponent + 0.05).truncatingRemainder(dividingBy: 1), saturation: c.saturationComponent * 0.6,
                        brightness: min(1, c.brightnessComponent + 0.12), alpha: 1).usingColorSpace(.sRGB) ?? .white
        return String(format: "#%02x%02x%02x", Int(n.redComponent * 255), Int(n.greenComponent * 255), Int(n.blueComponent * 255))
    }

    private var hsb: (h: Double, s: Double, b: Double) {
        let c = NSColor(Color(hex: colors.first ?? "#2f3bf0")).usingColorSpace(.sRGB) ?? .blue
        return (c.hueComponent, c.saturationComponent, c.brightnessComponent)
    }
    /// Buttons and ticks: dark enough for white text whatever the theme.
    var accent: Color {
        if self == .cra { return Color(hex: "#3139fb") }
        let c = hsb
        return Color(hue: c.h, saturation: min(1, c.s * 1.25 + 0.12), brightness: 0.4)
    }
    /// The card's right side: a breath of the theme's colour.
    func tint(dark: Bool) -> Color {
        let c = hsb
        return dark ? Color(hue: c.h, saturation: min(0.35, c.s * 0.4), brightness: 0.2)
            : Color(hue: c.h, saturation: min(0.11, c.s * 0.14), brightness: 0.975)
    }
    /// A window's sidebar in the theme's colour.
    func sidebar(dark: Bool) -> Color {
        let c = hsb
        return dark ? Color(hue: c.h, saturation: min(0.4, c.s * 0.45), brightness: 0.27)
            : Color(hue: c.h, saturation: min(0.24, c.s * 0.3), brightness: 0.96)
    }
    func color(_ i: Int) -> Color { Color(hex: colors[i % max(1, colors.count)]) }
}

/// Greys and grounds, light and dark.
struct WelcomeInk {
    let dark: Bool
    var ground: Color { dark ? Color(white: 0.115) : .white }
    var title: Color { dark ? .white : Color(white: 0.05) }
    var body: Color { dark ? Color(white: 0.7) : Color(white: 0.38) }
    var faint: Color { dark ? Color(white: 0.5) : Color(white: 0.6) }
    var row: Color { dark ? Color(white: 0.17) : .white }
    var line: Color { dark ? Color(white: 0.3) : Color(white: 0.88) }
}

// MARK: - Time

private struct WelcomeFixedTimeKey: EnvironmentKey { static let defaultValue: Double? = nil }
extension EnvironmentValues {
    /// Draws every moving part at this second instead of now: for videos and pictures of the welcome.
    var welcomeFixedTime: Double? {
        get { self[WelcomeFixedTimeKey.self] }
        set { self[WelcomeFixedTimeKey.self] = newValue }
    }
}

/// Redraws its content every frame with the seconds since `start`. Still under Reduce Motion.
struct WelcomeTicker<Content: View>: View {
    var start: Date
    var still: Double = 0
    @ViewBuilder var content: (Double) -> Content
    @Environment(\.welcomeFixedTime) private var fixed
    var body: some View {
        if let fixed { content(fixed) } else if ReduceMotion.isOn { content(still) } else {
            TimelineView(.animation) { content(max(0, $0.date.timeIntervalSince(start))) }
        }
    }
}

// MARK: - Backdrop

/// The window's ground: slow soft lights in the palette's colours, with grain. Drawn with radial gradients, which cost
/// far less each frame than a blur this size.
struct WelcomeBackdrop: View {
    let palette: WelcomePalette
    let t: Double
    var glow: WelcomeGlow?
    /// 1 before a theme is picked: a deep blue with light moving over it. Themes sit flatter.
    private var deep: Bool { palette == .cra }

    var body: some View {
        Canvas { ctx, size in
            let base = palette.color(0)
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(base))
            let lights: [(color: Color, x: Double, y: Double, r: Double, a: Double, speed: Double)] = [
                (palette.color(1), 0.3, 0.3, 0.62, 0.95, 0.53),
                (deep ? Color(hex: "#1c1fc4") : palette.color(2), 0.52, 0.6, 0.55, 0.75, 0.4),
                (palette.color(2), 0.74, 0.4, 0.5, deep ? 0.6 : 0.85, 0.47),
                (deep ? Color(hex: "#8fc2ff") : palette.color(1), 0.6, 0.36, 0.36, 0.5, 0.6),
                (deep ? Color(hex: "#6a4df0") : palette.color(0), 0.3, 0.72, 0.5, 0.7, 0.35),
            ]
            for (i, l) in lights.enumerated() {
                let q = Double(i) * 1.7
                let c = CGPoint(x: (l.x + 0.42 * sin(t * l.speed + q)) * size.width,
                                y: (l.y + 0.46 * cos(t * l.speed * 0.83 + q)) * size.height)
                let r = l.r * size.width * (1 + 0.08 * sin(t * l.speed * 1.3 + q))
                // Five stops of a smooth fall-off, so no light shows a rim.
                let stops = [0, 0.25, 0.5, 0.75, 1].map { p in
                    Gradient.Stop(color: l.color.opacity(l.a * (1 - WelcomeEase.inOut(p))), location: p)
                }
                ctx.fill(Path(CGRect(origin: .zero, size: size)),
                         with: .radialGradient(Gradient(stops: stops), center: c, startRadius: 0, endRadius: r))
            }
            if let glow, glow.strength > 0 {
                ctx.fill(Path(CGRect(origin: .zero, size: size)),
                         with: .radialGradient(Gradient(colors: [glow.color.opacity(glow.strength), glow.color.opacity(0)]),
                                               center: CGPoint(x: glow.center.x * size.width, y: glow.center.y * size.height),
                                               startRadius: 0, endRadius: glow.radius))
            }
        }
        .overlay {
            Image(nsImage: WelcomeGrain.image).resizable(resizingMode: .tile).opacity(0.1).blendMode(.overlay)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// One more round light on the backdrop, for the opening. It is drawn there because its strength changes: as a view of its
/// own, a RadialGradient is redrawn on the processor each frame (12 frames a second) and a second Canvas halves the rate.
struct WelcomeGlow {
    var color: Color
    var strength: Double
    var center: UnitPoint = .center
    var radius: CGFloat
}

/// A tile of film grain, made once.
enum WelcomeGrain {
    static let image: NSImage = {
        let n = 128
        var seed: UInt64 = 0x9E37_79B9_7F4A_7C15
        let bytes = (0..<n * n).map { _ -> UInt8 in
            seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17
            return UInt8(truncatingIfNeeded: seed >> 24)
        }
        let cg = CGDataProvider(data: Data(bytes) as CFData).flatMap {
            CGImage(width: n, height: n, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: n, space: CGColorSpaceCreateDeviceGray(),
                    bitmapInfo: [], provider: $0, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        }
        return cg.map { NSImage(cgImage: $0, size: NSSize(width: n / 2, height: n / 2)) } ?? NSImage()
    }()
}

/// The setup's divider: a panel whose right edge is one soft wave, with a thin line in the accent along it.
struct WavyPanel: View {
    let ink: WelcomeInk
    let palette: WelcomePalette
    var body: some View {
        ZStack {
            WavyEdge(closed: true).fill(ink.ground)
            // The accent is too dark on the dark ground.
            WavyEdge(closed: false).stroke(ink.dark ? Color(hex: CraMarkShape.Segment.blue.hex) : palette.accent, lineWidth: WavyEdge.line)
        }
    }
}

/// A sine down the right side, inside the frame with its line; `closed` takes in all that is left of it.
struct WavyEdge: Shape {
    static let line: CGFloat = 1
    var closed: Bool
    var pitch: CGFloat = 14
    /// From the middle to a crest.
    var height: CGFloat = 1.6
    func path(in rect: CGRect) -> Path {
        // Whole waves, so both ends look alike.
        let waves = max(1, (rect.height / pitch).rounded()), middle = rect.maxX - height - Self.line / 2
        let steps = Int(rect.height.rounded(.up))
        var p = Path()
        p.addLines((0...max(1, steps)).map { i in
            let part = CGFloat(i) / CGFloat(max(1, steps))
            return CGPoint(x: middle + height * sin(part * waves * 2 * .pi), y: rect.minY + part * rect.height)
        })
        if closed {
            p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            p.addLine(to: rect.origin)
            p.closeSubpath()
        }
        return p
    }
}

// MARK: - Controls

struct WelcomeButton: View {
    let title: String
    let palette: WelcomePalette
    var enabled = true
    let action: () -> Void
    @State private var hover = false
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: WelcomeMetrics.TypeSize.body, weight: .semibold))
                .foregroundStyle(.white.opacity(enabled ? 1 : 0.85))
                .frame(maxWidth: .infinity).frame(height: WelcomeMetrics.buttonHeight)
                .background(RoundedRectangle(cornerRadius: WelcomeMetrics.buttonCorner).fill(palette.accent))
                .brightness(hover && enabled ? 0.06 : 0)
                .opacity(enabled ? 1 : 0.75)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .keyboardShortcut(.defaultAction)
        .onHover { hover = $0 }
        .animation(.easeOut(duration: Design.Motion.hover), value: hover)
    }
}

struct WelcomeLink: View {
    let title: String
    var symbol: String?
    let palette: WelcomePalette
    let ink: WelcomeInk
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let symbol { Image(systemName: symbol) }
                Text(title)
            }
            .font(.system(size: WelcomeMetrics.TypeSize.small, weight: .medium))
            .foregroundStyle(ink.dark ? ink.body : palette.accent)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct WelcomeRadio: View {
    let on: Bool
    let palette: WelcomePalette
    let ink: WelcomeInk
    var body: some View {
        Circle().strokeBorder(on ? palette.accent : ink.faint, lineWidth: 1.5)
            .overlay(Circle().fill(palette.accent).padding(4).scaleEffect(on ? 1 : 0.2).opacity(on ? 1 : 0))
            .background(Circle().fill(.white))
            .frame(width: 18, height: 18)
            .animation(.spring(response: 0.28, dampingFraction: 0.6), value: on)
    }
}

/// An animated C that plays again at a click. With Reduce Motion there is nothing to play, so it is only a picture.
struct WelcomeReplay<Mark: View>: View {
    let action: () -> Void
    @ViewBuilder var mark: Mark
    var body: some View {
        Button(action: action) { mark.contentShape(Rectangle()) }
            .buttonStyle(.plain)
            .allowsHitTesting(!ReduceMotion.isOn)
    }
}
