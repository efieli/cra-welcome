import AppKit
import CraCore
import SwiftUI

/// A small drawn Cra window (1000 × 620), for the welcome's demo and first steps. Everything in it is a number, so a
/// moment of it is a value: `MiniBrowser(state: …)`.
struct MiniBrowserState: Equatable {
    /// Which space shows; 1.5 is half way through a swipe from the second to the third.
    var space: Double = 0
    /// 1 with the sidebar out, 0 with it slid away.
    var sidebar: Double = 1
    /// How far the second page has come in beside the first (Reading only).
    var split: Double = 1
    /// How far the open tab has been carried up to the pinned ones (Weekend only).
    var pin: Double = 0
    /// The command bar, 0 to 1, and how much of its text is typed.
    var bar: Double = 0
    var typed: Double = 0
    /// Another theme's colours instead of the space's own, and how far they have come in.
    var colors: [String]?
    var pointer: CGPoint?
}

struct MiniSpace {
    struct Row { let icon: MiniIcon.Kind; let title: String }
    let emoji, name, url: String
    let colors: [String]
    let favorites: [MiniIcon.Kind]
    let pinned: [Row]
    let open: Row
    let page: String

    static let all = [
        MiniSpace(emoji: "🎨", name: "Studio", url: "unsplash.com", colors: ["#e59f9a", "#e8b0a4"], favorites: [.stars, .figma, .notion],
                  pinned: [Row(icon: .music, title: "Spotify"), Row(icon: .folder, title: "Moodboard"), Row(icon: .folder, title: "Launch")],
                  open: Row(icon: .unsplash, title: "Flowers"), page: "page-flowers"),
        MiniSpace(emoji: "🌱", name: "Personal", url: "metmuseum.org", colors: ["#c4b5f3", "#cdbdf0"], favorites: [.music, .notion, .stars, .apple],
                  pinned: [Row(icon: .folder, title: "Trip to New York"), Row(icon: .folder, title: "Recipes")],
                  open: Row(icon: .met, title: "Irises"), page: "page-irises"),
        MiniSpace(emoji: "🏕️", name: "Weekend", url: "unsplash.com", colors: ["#a5d3ad", "#b4dcb4"], favorites: [.music, .wiki, .apple],
                  pinned: [Row(icon: .folder, title: "Cabin plans")],
                  open: Row(icon: .unsplash, title: "Mountain lakes"), page: "page-lakes"),
        MiniSpace(emoji: "📚", name: "Reading", url: "metmuseum.org", colors: ["#a9c3ee", "#bacdf0"], favorites: [.stars, .notion, .music],
                  pinned: [Row(icon: .folder, title: "Prints")],
                  open: Row(icon: .met, title: "The Great Wave"), page: "art-wave"),
    ]
}

/// What a space of the small window is drawn in.
struct MiniLook {
    var stops: [Color]
    var dark = false
    var folder: WelcomeFolder.Tones
    var ink: Color { dark ? .white : .black }
    /// The open tab's row.
    var row: Color { .white.opacity(dark ? 0.2 : 0.75) }

    init(space: MiniSpace) {
        stops = space.colors.map { Color(hex: $0) }
        folder = WelcomeFolder.Tones(theme: space.colors[0])
    }

    /// A theme as Cra's sidebar shows it: its palette's colours, over the grey its material gives: Cra's own figure for dark, lighter than it for light, where it looked dull
    /// on the welcome's pale ground.
    @MainActor init(theme: SpaceTheme) {
        let p = theme.palette
        let grey = Color(white: p.isDark ? 0.2 : 0.95)
        stops = p.gradientColors.map { grey.blendedToward($0, p.gradientAlpha) }
        dark = p.isDark
        folder = WelcomeFolder.Tones(outline: p.folderTint, front: p.folderFill, back: p.folderBack)
    }
}

extension SpaceTheme {
    /// The theme as it shows now with its hues turned: a neighbour of it, for the other spaces beside the one that has it.
    func turned(_ degrees: Double) -> SpaceTheme {
        guard degrees != 0 else { return self }
        func turn(_ hex: String) -> String {
            guard let c = HexColor.components(hex) else { return hex }
            let (h, s, v) = Self.hsb(c.r, c.g, c.b)
            let o = Self.rgb(h: (h + degrees / 360).truncatingRemainder(dividingBy: 1), s: s, v: v)
            return String(format: "#%02X%02X%02X", Int((o.0 * 255).rounded()), Int((o.1 * 255).rounded()), Int((o.2 * 255).rounded()))
        }
        var t = shown
        t.colors = t.colors.map(turn)
        t.accent = t.accent.map(turn)
        t.extendedColors = nil
        return t
    }
}

struct MiniBrowser: View {
    static let size = CGSize(width: 1000, height: 620)
    static let sidebarWidth: CGFloat = 200
    private static let gap: CGFloat = 8
    /// A 40 pt favorite here is 47 in Cra.
    private static let tile: CGFloat = 40 / FavoritesLayout.tileHeight
    var state = MiniBrowserState()
    /// The theme picked in the setup, for the space `home`; the others take its neighbours. Without one each space has its own colours.
    var theme: SpaceTheme?
    var home = 0

    private func look(_ i: Int) -> MiniLook {
        guard let theme else { return MiniLook(space: MiniSpace.all[i]) }
        let n = MiniSpace.all.count
        return MiniLook(theme: theme.turned(Double((i - home + n) % n) * 55))
    }

    var body: some View {
        let s = state, i = min(MiniSpace.all.count - 1, max(0, Int(s.space))), f = s.space - Double(i)
        let next = min(MiniSpace.all.count - 1, i + 1)
        let side = Self.sidebarWidth * s.sidebar
        let here = look(i), there = f > 0 ? look(next) : here
        ZStack(alignment: .topLeading) {
            ground(here.stops)
            ground(there.stops).opacity(f)
            if let colors = s.colors { ground(colors.map { Color(hex: $0) }) }
            Group {
                sidebar(MiniSpace.all[i], index: i, look: here).offset(x: -f * Self.sidebarWidth).opacity(1 - f * 0.7)
                if f > 0 { sidebar(MiniSpace.all[next], index: next, look: there).offset(x: (1 - f) * Self.sidebarWidth).opacity(0.3 + f * 0.7) }
            }
            .frame(width: Self.sidebarWidth, height: Self.size.height, alignment: .topLeading)
            .clipped()
            .offset(x: -Self.sidebarWidth * (1 - s.sidebar))
            chrome(f < 0.5 ? here.ink : there.ink).offset(x: -Self.sidebarWidth * (1 - s.sidebar))
            Group {
                page(i)
                if f > 0 { page(next).opacity(f) }
            }
            .frame(width: Self.size.width - side - Self.gap - (1 - s.sidebar) * Self.gap, height: Self.size.height - 2 * Self.gap)
            .offset(x: side + (1 - s.sidebar) * Self.gap, y: Self.gap)
            if s.bar > 0 { commandBar }
            if let p = s.pointer {
                Image(systemName: "cursorarrow").font(.system(size: WelcomeMetrics.TypeSize.glyph, weight: .medium))
                    .foregroundStyle(.black).shadow(color: .white, radius: 0.8).shadow(color: .black.opacity(0.3), radius: 2, y: 1)
                    .position(p)
            }
        }
        .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading)
        .environment(\.colorScheme, here.dark ? .dark : .light)
        .clipShape(RoundedRectangle(cornerRadius: WelcomeMetrics.browserCorner))
        .overlay(RoundedRectangle(cornerRadius: WelcomeMetrics.browserCorner).strokeBorder(.white.opacity(0.35), lineWidth: 0.7))
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private func ground(_ c: [Color]) -> some View {
        LinearGradient(colors: c, startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    // MARK: Sidebar

    private func chrome(_ ink: Color) -> some View {
        HStack(spacing: 7) {
            ForEach(["#ec6a5e", "#f4bf4f", "#61c554"], id: \.self) { Circle().fill(Color(hex: $0)).frame(width: 9, height: 9) }
            Image(systemName: "sidebar.left").padding(.leading, 5)
            Spacer()
            Image(systemName: "arrow.left").opacity(0.5)
            Image(systemName: "arrow.right").opacity(0.5).padding(.horizontal, 3)
            Image(systemName: "arrow.clockwise")
        }
        .font(.system(size: WelcomeMetrics.TypeSize.mini, weight: .medium)).foregroundStyle(ink.opacity(0.55))
        .padding(.horizontal, 13).frame(width: Self.sidebarWidth, height: 34)
    }

    private func sidebar(_ space: MiniSpace, index: Int, look: MiniLook) -> some View {
        let pinning = index == 2 ? state.pin : 0
        let split = index == 3 ? state.split : 0
        let rowH: CGFloat = 34, first: CGFloat = 156
        let pinnedEnd = first + CGFloat(space.pinned.count) * rowH
        // The open tab goes from under New Tab to under the pinned rows, and the line and New Tab make room for it.
        let lineY = pinnedEnd + 8 + rowH * pinning
        let openY = WelcomeEase.mix(pinnedEnd + 16 + rowH, pinnedEnd, pinning)
        let ink = look.ink
        return ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: WelcomeMetrics.browserCorner).fill(Color(SidebarTones.pill(dark: look.dark))).frame(width: 180, height: 30)
                .overlay(alignment: .leading) { Text(space.url).font(.system(size: WelcomeMetrics.TypeSize.small)).foregroundStyle(ink.opacity(0.8)).padding(.leading, 11) }
                .offset(x: 10, y: 38)
            // Cra's own tiles, at the size of the rest of this small window.
            HStack(spacing: FavoritesLayout.gap * Self.tile) {
                ForEach(Array(space.favorites.enumerated()), id: \.offset) { _, icon in
                    WelcomeFavoriteTile(scale: Self.tile, dark: look.dark) { MiniIcon(kind: icon, size: 16 * Self.tile, ink: ink) }
                }
            }
            .frame(width: 180).offset(x: 10, y: 76)
            HStack(spacing: 8) {
                Text(space.emoji).font(.system(size: WelcomeMetrics.TypeSize.small)).frame(width: 17)
                Text(space.name).font(.system(size: WelcomeMetrics.TypeSize.small, weight: .semibold)).foregroundStyle(ink.opacity(0.5))
            }
            .frame(height: 30).offset(x: 17, y: 124)
            ForEach(Array(space.pinned.enumerated()), id: \.offset) { n, r in
                row(r, weight: r.icon == .folder ? .semibold : .medium, look: look).offset(x: 10, y: first + CGFloat(n) * rowH)
            }
            Rectangle().fill(ink.opacity(0.12)).frame(width: 166, height: 1).offset(x: 17, y: lineY)
            HStack(spacing: 8) {
                Image(systemName: "plus").frame(width: 17)
                Text(L10n.tr("New Tab"))
            }
            .font(.system(size: WelcomeMetrics.TypeSize.small)).foregroundStyle(ink.opacity(0.5))
            .frame(height: 30).offset(x: 17, y: lineY + 8)
            openRow(space.open, look: look, split: split, lifted: pinning > 0 && pinning < 1).offset(x: 10, y: openY)
            HStack(spacing: 0) {
                Image(systemName: "archivebox").opacity(0.6)
                Spacer()
                ForEach(Array(MiniSpace.all.enumerated()), id: \.offset) { n, s in
                    Text(s.emoji).opacity(n == index ? 1 : 0.35).grayscale(n == index ? 0 : 1).padding(.horizontal, 4)
                }
                Spacer()
                Image(systemName: "plus").opacity(0.6)
            }
            .font(.system(size: WelcomeMetrics.TypeSize.mini)).foregroundStyle(ink.opacity(0.7))
            .frame(width: 172).offset(x: 14, y: Self.size.height - 30)
        }
        .frame(width: Self.sidebarWidth, height: Self.size.height, alignment: .topLeading)
    }

    private func row(_ r: MiniSpace.Row, weight: Font.Weight, look: MiniLook, width: CGFloat = 180) -> some View {
        HStack(spacing: 8) {
            Group {
                if r.icon == .folder { WelcomeFolder(tones: look.folder, size: 13.5) } else { MiniIcon(kind: r.icon, size: 14, ink: look.ink) }
            }
            .frame(width: 17)
            Text(r.title).font(.system(size: WelcomeMetrics.TypeSize.small, weight: weight)).foregroundStyle(look.ink.opacity(0.85)).lineLimit(1)
        }
        .padding(.leading, 7).padding(.trailing, 4).frame(width: width, height: 30, alignment: .leading)
    }

    private func openRow(_ r: MiniSpace.Row, look: MiniLook, split: Double, lifted: Bool) -> some View {
        let half = 180 - 91 * split
        return ZStack(alignment: .leading) {
            RoundedRectangle(cornerRadius: WelcomeMetrics.browserCorner).fill(look.row)
                .shadow(color: .black.opacity(lifted ? 0.25 : 0.08), radius: lifted ? 8 : 1, y: lifted ? 4 : 0.5)
            HStack(spacing: 2) {
                row(r, weight: .medium, look: look, width: half)
                if split > 0 {
                    row(MiniSpace.Row(icon: .met, title: "Water Lilies"), weight: .medium, look: look, width: max(0, 180 - half - 2)).clipped()
                        .overlay(alignment: .leading) { Rectangle().fill(look.ink.opacity(0.12)).frame(width: 1, height: 16) }
                        .opacity(split)
                }
            }
        }
        .frame(width: 180, height: 30)
    }

    // MARK: Pages

    @ViewBuilder private func page(_ i: Int) -> some View {
        if i == 3 {
            GeometryReader { g in
                let half = (g.size.width - Self.gap) / 2, w = WelcomeEase.mix(g.size.width, half, state.split)
                ZStack(alignment: .topLeading) {
                    artPage("art-wave", focused: state.split > 0).frame(width: w, height: g.size.height)
                    artPage("art-lilies", focused: false).frame(width: half, height: g.size.height)
                        .offset(x: w + Self.gap).opacity(WelcomeEase.clamp(state.split * 1.6))
                }
                .frame(width: g.size.width, height: g.size.height, alignment: .topLeading).clipped()
            }
        } else {
            sheet(focused: false) { WelcomePictures.image(MiniSpace.all[i].page).resizable().aspectRatio(contentMode: .fill) }
        }
    }

    private func artPage(_ name: String, focused: Bool) -> some View {
        sheet(focused: focused) {
            Color(hex: "#f6f3ed").overlay {
                WelcomePictures.image(name).resizable().aspectRatio(contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: WelcomeMetrics.badgeCorner)).padding(28)
            }
        }
    }

    private func sheet<C: View>(focused: Bool, @ViewBuilder _ content: () -> C) -> some View {
        let shape = RoundedRectangle(cornerRadius: WelcomeMetrics.browserCorner - 3)
        return Color.white.overlay(alignment: .topLeading) { content() }.clipShape(shape)
            .overlay(shape.strokeBorder(Color(hex: "#2b5fc0"), lineWidth: focused ? 1.6 : 0).opacity(state.split))
            .compositingGroup()
            .shadow(color: .black.opacity(0.16), radius: 3, y: 1)
    }

    private var commandBar: some View {
        let text = "wikipedia.org"
        return HStack(spacing: 12) {
            Image(systemName: "magnifyingglass").foregroundStyle(.black.opacity(0.45))
            Text(state.typed > 0 ? String(text.prefix(Int((Double(text.count) * state.typed).rounded()))) : L10n.tr("Search or Enter URL…"))
                .foregroundStyle(.black.opacity(state.typed > 0 ? 0.85 : 0.4))
            Spacer()
        }
        .font(.system(size: WelcomeMetrics.TypeSize.glyph))
        .padding(.horizontal, 20).frame(width: 520, height: 60)
        .background(RoundedRectangle(cornerRadius: WelcomeMetrics.pickerCorner).fill(.white))
        .compositingGroup()
        .shadow(color: .black.opacity(0.3), radius: 28, y: 12)
        .scaleEffect(0.94 + 0.06 * state.bar).opacity(state.bar)
        .position(x: Self.size.width / 2, y: 230)
    }
}

/// The welcome's pictures (resources/brand/welcome), loaded once.
enum WelcomePictures {
    nonisolated(unsafe) private static var cache: [String: NSImage] = [:]
    static func url(_ name: String, _ ext: String) -> URL? {
        Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "brand/welcome")
    }
    @MainActor static func image(_ name: String) -> Image {
        if let hit = cache[name] { return Image(nsImage: hit) }
        let img = url(name, "jpg").flatMap { NSImage(contentsOf: $0) } ?? NSImage()
        cache[name] = img
        return Image(nsImage: img)
    }
}

/// Site icons drawn small.
struct MiniIcon: View {
    enum Kind { case stars, figma, notion, music, folder, unsplash, met, wiki, apple }
    let kind: Kind
    var size: CGFloat = 16
    /// For a glyph with no ground of its own.
    var ink = Color.black
    var body: some View {
        Group {
            switch kind {
            case .stars: tile(.white) { Text("✶✶").font(.system(size: size * 0.46, weight: .black)).tracking(-1).foregroundStyle(.black) }
            case .notion: site("notion")
            case .figma: site("figma")
            case .music: site("spotify")
            case .apple:
                Circle().fill(Color(hex: "#e3ecfb")).overlay {
                    Image(systemName: "apple.logo").font(.system(size: size * 0.56)).foregroundStyle(Color(hex: "#1d6ff2"))
                }
            case .wiki: tile(.white) { Text("W").font(.system(size: size * 0.66, weight: .medium, design: .serif)).foregroundStyle(.black) }
            case .met: tile(Color(hex: "#e4002b")) {
                VStack(spacing: -size * 0.12) { Text(verbatim: "THE"); Text(verbatim: "MET") }
                    .font(.system(size: size * 0.36, weight: .bold, design: .serif)).foregroundStyle(.white)
            }
            case .unsplash:
                VStack(spacing: size * 0.1) {
                    Rectangle().frame(width: size * 0.36, height: size * 0.26)
                    Path { p in
                        let w = size, h = size * 0.54
                        p.addLines([.zero, CGPoint(x: w * 0.32, y: 0), CGPoint(x: w * 0.32, y: h * 0.5), CGPoint(x: w * 0.68, y: h * 0.5),
                                    CGPoint(x: w * 0.68, y: 0), CGPoint(x: w, y: 0), CGPoint(x: w, y: h), CGPoint(x: 0, y: h)])
                    }.frame(width: size, height: size * 0.54)
                }.foregroundStyle(ink)
            case .folder: EmptyView() // Drawn in its space's colours: WelcomeFolder.
            }
        }
        .frame(width: size, height: size)
    }
    private func tile<C: View>(_ c: Color, @ViewBuilder _ content: () -> C) -> some View {
        RoundedRectangle(cornerRadius: size * 0.2).fill(c).overlay { content() }
    }
    @ViewBuilder private func site(_ name: String) -> some View {
        if let icon = WelcomeSites.icon(named: name) { Image(nsImage: icon).resizable().interpolation(.high).aspectRatio(contentMode: .fit) }
    }
}
