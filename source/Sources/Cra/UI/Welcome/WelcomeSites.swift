import AppKit
import CraCore
import SwiftUI

/// The icons of the sites the welcome shows (resources/brand/welcome/sites). An icon from the browser imported from
/// always comes first; these stand in on a Mac that has none yet.
@MainActor enum WelcomeSites {
    private static let names = [
        "mail.google.com": "gmail", "calendar.google.com": "calendar", "app.slack.com": "slack", "notion.so": "notion",
        "github.com": "github", "figma.com": "figma", "youtube.com": "youtube", "open.spotify.com": "spotify",
        "drive.google.com": "drive",
    ]
    private static var icons: [String: NSImage] = [:]
    private static var looks: [ObjectIdentifier: Look] = [:]

    /// What the sidebar reads from an icon's pixels, by its own rules.
    struct Look {
        /// The main colour, for the open tile's rim (FavoriteSelectionTint).
        var color: String?
        /// A one-colour glyph with see-through parts, dark or light; nil for any other icon (FaviconCache.glyphIsDark). It is
        /// drawn in the other tone on a ground of its own.
        var glyphDark: Bool?
    }

    static func icon(host: String) -> NSImage? { names[host].flatMap(icon(named:)) }

    static func icon(named name: String) -> NSImage? {
        if let hit = icons[name] { return hit }
        let image = Bundle.main.url(forResource: name, withExtension: "svg", subdirectory: "brand/welcome/sites").flatMap { NSImage(contentsOf: $0) }
        icons[name] = image
        return image
    }

    static func look(_ image: NSImage) -> Look {
        let id = ObjectIdentifier(image)
        if let hit = looks[id] { return hit }
        let side = 32
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        pixels.withUnsafeMutableBytes { buffer in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let c = CGContext(data: buffer.baseAddress, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                                    space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: false)
            image.draw(in: NSRect(x: 0, y: 0, width: side, height: side))
            NSGraphicsContext.restoreGraphicsState()
        }
        let look = Look(color: FavoriteSelectionTint.mainColor(rgba: pixels, width: side, height: side), glyphDark: glyphIsDark(pixels))
        looks[id] = look
        return look
    }

    private static func glyphIsDark(_ buf: [UInt8]) -> Bool? {
        let w = 32, h = 32
        var opaque = 0, dark = 0, light = 0
        for i in stride(from: 0, to: buf.count, by: 4) where buf[i + 3] > 128 {
            let a = Double(buf[i + 3])
            let r = Double(buf[i]) / a, g = Double(buf[i + 1]) / a, b = Double(buf[i + 2]) / a
            opaque += 1
            guard max(r, g, b) - min(r, g, b) < 0.15 else { continue }
            let l = 0.2126 * r + 0.7152 * g + 0.0722 * b
            if l < 0.3 { dark += 1 } else if l > 0.75 { light += 1 }
        }
        // Mostly see-through and almost every visible pixel the same gray.
        var v: Bool?
        if opaque > 20, opaque < w * h * 85 / 100 {
            if Double(dark) / Double(opaque) > 0.92 { v = true } else if Double(light) / Double(opaque) > 0.92 { v = false }
        }
        return v
    }
}

/// A favorite's tile as the sidebar draws it, `scale` times its size: 47 pt tall, 12 pt continuous corners, a 16 pt icon,
/// and on the open one a white wash, a 2 pt rim in the icon's main colour and a soft shadow. The numbers are the
/// sidebar's: FavoritesLayout, FavoriteTileMetrics, SidebarTones, FavoriteFill, FavoriteRim, FavoriteTileShadow.
struct WelcomeFavoriteTile<Icon: View>: View {
    static var corner: CGFloat { 12 }
    static var icon: CGFloat { 16 }
    var scale: CGFloat = 1
    var dark = false
    var hover = false
    var open = false
    /// The icon's main colour; nil for one without colour.
    var color: String?
    @ViewBuilder var content: Icon
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Self.corner * scale, style: .continuous)
        let rim = FavoriteRim.arc(mainColor: color, dark: dark), fill = FavoriteFill.arc(mainColor: color, dark: dark)
        let shadow = FavoriteTileShadow.arc(selected: true)
        ZStack {
            if open {
                // Only outside the tile: its fill lets what is under it through.
                if let shadow {
                    shape.fill(.black).shadow(color: .black.opacity(shadow.opacity * 2), radius: shadow.radius * scale, y: shadow.offsetDown * scale)
                        .overlay { shape.fill(.black).blendMode(.destinationOut) }.compositingGroup()
                }
                shape.fill(Color(hex: fill.color).opacity(fill.alpha))
                shape.strokeBorder(Color(hex: rim.colors[0]).opacity(rim.opacity), lineWidth: 2 * scale)
            } else {
                shape.fill(Color(hover ? SidebarTones.pillHover(dark: dark) : SidebarTones.pill(dark: dark)))
            }
            content
        }
        .frame(height: FavoritesLayout.tileHeight * scale)
        .contentShape(shape)
    }
}

/// The sidebar's closed folder (FolderGlyphView): a back panel with its tab, a front panel, both outlined, in the tones of
/// the space's colour.
struct WelcomeFolder: View {
    struct Tones {
        var outline, front, back: Color
        init(outline: Color, front: Color, back: Color) { (self.outline, self.front, self.back) = (outline, front, back) }
        /// A light space's.
        init(theme: String) {
            let t = FolderTones(themeColor: theme, dark: false)
            func color(_ c: RGB) -> Color { Color(.sRGB, red: c.r, green: c.g, blue: c.b) }
            self.init(outline: color(t.outline), front: color(t.front), back: color(t.back))
        }
    }
    let tones: Tones
    var size: CGFloat = 16
    var body: some View {
        let u = size / 16
        let r = 2 * u, line = StrokeStyle(lineWidth: 1.25 * u, lineJoin: .round)
        let back = Path { p in
            p.move(to: CGPoint(x: r, y: 0))
            p.addLine(to: CGPoint(x: 6.5 * u, y: 0))
            p.addLine(to: CGPoint(x: 9.5 * u, y: 2 * u))
            p.addArc(tangent1End: CGPoint(x: size, y: 2 * u), tangent2End: CGPoint(x: size, y: size), radius: r)
            p.addArc(tangent1End: CGPoint(x: size, y: size), tangent2End: CGPoint(x: 0, y: size), radius: r)
            p.addArc(tangent1End: CGPoint(x: 0, y: size), tangent2End: .zero, radius: r)
            p.addArc(tangent1End: .zero, tangent2End: CGPoint(x: size, y: 0), radius: r)
            p.closeSubpath()
        }
        let front = Path(roundedRect: CGRect(x: 0, y: 4 * u, width: size, height: 12 * u), cornerRadius: r)
        ZStack {
            back.fill(tones.back); back.stroke(tones.outline, style: line)
            front.fill(tones.front); front.stroke(tones.outline, style: line)
        }
        .frame(width: size, height: size)
    }}
