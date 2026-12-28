import SwiftUI
import CraCore
/// The film: 18 s, timed as Arc's demo.mov (gallery with the sidebar away and back, spaces, split view, themes).
struct DemoScene: View {
    static let length = 18.0
    static let themes = ["#8fb4ee", "#f08a96", "#f2d35c", "#f0a878", "#8fdc86", "#6cc8dc", "#a08af0"]
    let t: Double
    var body: some View {
        func k(_ a: [(t: Double, v: Double)]) -> Double { WelcomeEase.keys(t, a) }
        let picker = k([(12.2, 0), (12.8, 1), (16.9, 1), (17.3, 0)])
        // Theme i holds, then blends into i + 1.
        let q = k([(12.9, 0), (13.3, 1), (13.55, 1), (13.95, 2), (14.2, 2), (14.6, 3), (14.85, 3), (15.25, 4), (15.5, 4), (15.9, 5), (16.15, 5), (16.55, 6)])
        let hex = mix(q)
        let s = MiniBrowserState(space: k([(4.2, 0), (4.8, 1), (6.7, 1), (7.3, 2), (9.2, 2), (9.8, 3)]),
                                 sidebar: k([(1.1, 1), (1.6, 0), (2.8, 0), (3.3, 1)]),
                                 split: k([(10.3, 0), (11.1, 1)]),
                                 colors: q > 0 ? [mix(hex, "#ffffff", 0.18), hex] : nil)
        return ZStack(alignment: .topLeading) {
            MiniBrowser(state: s)
            // Cra's own editor. It reads its theme once, so each colour is a new one.
            SpaceStyleEditor(theme: SpaceThemeVariants.theme(key: three(hex), intensity: 0.55, noise: 0.15, appearance: "light", wheel: .analogous)) { _ in }
                .id(hex)
                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(.black).padding(1).shadow(color: .black.opacity(0.22), radius: 14, y: 5))
                .offset(x: 214, y: 636 - 578 * picker)
                .opacity(picker > 0 ? 1 : 0)
            // Back to the first space, so the loop has no seam.
            if t > 17.3 { MiniBrowser().opacity(k([(17.3, 0), (17.95, 1)])) }
        }
        .frame(width: 1000, height: 620, alignment: .topLeading).clipped()
    }
    /// The colour with the two + adds beside it.
    private func three(_ hex: String) -> [String] {
        (0..<2).reduce([hex]) { key, _ in SpaceColorWheel.adding(to: key, wheel: .analogous, held: nil).0 }
    }
    private func mix(_ q: Double) -> String {
        let i = min(Self.themes.count - 1, Int(q)), j = min(Self.themes.count - 1, i + 1), f = q - Double(i)
        return mix(Self.themes[i], Self.themes[j], f)
    }
    private func mix(_ a: String, _ b: String, _ f: Double) -> String {
        func rgb(_ s: String) -> [Double] { let v = Int(s.dropFirst(), radix: 16)!; return [v >> 16 & 255, v >> 8 & 255, v & 255].map(Double.init) }
        return "#" + zip(rgb(a), rgb(b)).map { String(format: "%02x", Int(($0 + ($1 - $0) * f).rounded())) }.joined()
    }
}
