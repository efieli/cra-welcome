import AppKit
import CraCore
import SwiftUI

// The right side of each step, and the first steps at the end.

// MARK: - Browser

struct BrowserArt: View {
    let model: WelcomeModel
    let ink: WelcomeInk
    var body: some View {
        let host = model.host
        let list = VStack(spacing: 14) {
            ForEach(host.browsers) { b in
                BrowserRow(browser: b, on: host.browser == b.id, model: model, ink: ink)
                if host.browser == b.id, host.profiles.count > 1 { profiles }
            }
            none
        }
        .padding(.vertical, 40).frame(maxWidth: .infinity)
        .animation(.spring(duration: WelcomeMetrics.Time.page, bounce: 0.15), value: host.browser)
        // Few enough to fit stand in the middle; more scroll under the card's edges.
        ViewThatFits(in: .vertical) {
            list
            ScrollView(showsIndicators: false) { list }
        }
    }

    private var profiles: some View {
        VStack(spacing: 0) {
            ForEach(model.host.profiles) { p in
                Button { model.host.toggle(profile: p.id) } label: {
                    HStack(spacing: 10) {
                        Image(systemName: p.on ? "checkmark.circle.fill" : "circle").foregroundStyle(p.on ? model.palette.accent : ink.faint)
                        Text(p.name).foregroundStyle(ink.title)
                        Spacer()
                    }
                    .font(.system(size: WelcomeMetrics.TypeSize.small)).padding(.horizontal, 14).frame(height: 36).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .frame(width: 252)
        .background(RoundedRectangle(cornerRadius: WelcomeMetrics.rowCorner).fill(ink.row.opacity(0.75)))
        .transition(.opacity.combined(with: .offset(y: -12)))
    }

    private var none: some View {
        Button { model.host.skipImport(); model.goPastImport() } label: {
            Text(L10n.tr("None of these. I like a fresh start."))
                .font(.system(size: WelcomeMetrics.TypeSize.body, weight: .medium)).foregroundStyle(ink.body)
                .frame(width: 276, height: 56)
                .background(RoundedRectangle(cornerRadius: WelcomeMetrics.rowCorner).strokeBorder(ink.faint.opacity(0.6), style: StrokeStyle(lineWidth: 1.2, dash: [5, 4])))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct BrowserRow: View {
    let browser: WelcomeBrowser
    let on: Bool
    let model: WelcomeModel
    let ink: WelcomeInk
    @State private var hover = false
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: WelcomeMetrics.rowCorner)
        Button { withAnimation { model.host.pick(browser: browser.id) } } label: {
            HStack(spacing: 0) {
                WelcomeRadio(on: on, palette: model.palette, ink: ink).padding(.horizontal, 20)
                VStack(alignment: .leading, spacing: 3) {
                    Text(browser.name).font(.system(size: WelcomeMetrics.TypeSize.row, weight: .medium)).foregroundStyle(ink.title)
                    if browser.isArc {
                        Text(L10n.tr("Import still works")).font(.system(size: WelcomeMetrics.TypeSize.small, weight: .medium)).foregroundStyle(ink.body)
                    }
                }
                Spacer()
                ZStack {
                    // The icon again, large and out of focus, gives each tile its browser's own colours.
                    Color(white: ink.dark ? 0.25 : 0.93)
                    if let icon = browser.icon {
                        Image(nsImage: icon).resizable().frame(width: 190, height: 190).blur(radius: 22).opacity(0.5)
                        Image(nsImage: icon).resizable().interpolation(.high).frame(width: 50, height: 50)
                    } else { Image(systemName: "globe").font(.system(size: WelcomeMetrics.TypeSize.bigGlyph)).foregroundStyle(ink.body) }
                }
                .frame(width: 92, height: 84).clipped()
            }
            .frame(width: 276, height: 84)
            .background(ink.row)
            .clipShape(shape)
            .overlay(shape.strokeBorder(on ? model.palette.accent : ink.line, lineWidth: on ? 2 : 1))
            .compositingGroup()
            .shadow(color: .black.opacity(hover ? 0.12 : 0.05), radius: hover ? 10 : 4, y: 3)
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

// MARK: - Apps

/// A corner of a Cra window at twice its size, where the picked apps light up as the open favorite does.
struct AppsArt: View {
    let model: WelcomeModel
    let ink: WelcomeInk
    private static let scale: CGFloat = 2
    private static let width: CGFloat = 326
    var body: some View {
        let host = model.host, cols = 3, gap = FavoritesLayout.gap * Self.scale
        let apps = Array(host.apps.prefix(9)), text = ink.dark ? Color.white : .black
        VStack(alignment: .leading, spacing: gap) {
            HStack(spacing: 14) {
                ForEach(["#ec6a5e", "#f4bf4f", "#61c554"], id: \.self) { Circle().fill(Color(hex: $0)).frame(width: 20, height: 20) }
                Image(systemName: "sidebar.left").padding(.leading, 6)
                Spacer()
                Image(systemName: "arrow.left").opacity(0.5)
                Image(systemName: "arrow.clockwise")
            }
            .font(.system(size: WelcomeMetrics.TypeSize.glyph, weight: .medium)).foregroundStyle(text.opacity(0.55))
            .padding(.horizontal, 6).frame(height: 24)
            .accessibilityHidden(true)
            RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color(SidebarTones.pill(dark: ink.dark))).frame(height: 56)
                .overlay(alignment: .leading) {
                    Text(L10n.tr("Search or Enter URL…")).font(.system(size: 22)).foregroundStyle(text.opacity(0.45)).lineLimit(1).padding(.horizontal, 20)
                }
                .accessibilityHidden(true)
            ForEach(0..<((apps.count + cols - 1) / cols), id: \.self) { r in
                HStack(spacing: gap) {
                    ForEach(apps[(r * cols)..<min(apps.count, (r + 1) * cols)]) { a in
                        AppTile(app: a, on: host.pickedApps.contains(a.id), dark: ink.dark, scale: Self.scale) { host.toggle(app: a.id) }
                    }
                }
            }
            HStack(spacing: 16) {
                Text(MiniSpace.all[1].emoji)
                Text(MiniSpace.all[1].name).fontWeight(.semibold).foregroundStyle(text.opacity(0.5))
            }
            .font(.system(size: 22)).padding(.leading, 16)
            .accessibilityHidden(true)
        }
        .frame(width: Self.width)
        .padding(20)
        .frame(width: 520, height: 560, alignment: .topLeading)
        .background(model.palette.sidebar(dark: ink.dark))
        .overlay(alignment: .topLeading) {
            // The page, inset in the window as Cra has it.
            RoundedRectangle(cornerRadius: WelcomeMetrics.pickerCorner).fill(ink.row).frame(width: 300, height: 600)
                .shadow(color: .black.opacity(0.16), radius: 5, y: 1).offset(x: Self.width + 40, y: 14)
        }
        .clipShape(RoundedRectangle(cornerRadius: WelcomeMetrics.pickerCorner))
        .compositingGroup()
        .shadow(color: .black.opacity(0.14), radius: 24, y: 8)
        .offset(x: 80, y: 40)
        .frame(width: WelcomeMetrics.card.width - WelcomeMetrics.column, height: WelcomeMetrics.card.height, alignment: .topLeading)
        .clipped()
    }
}

private struct AppTile: View {
    let app: WelcomeApp
    let on: Bool
    let dark: Bool
    let scale: CGFloat
    let toggle: () -> Void
    @State private var hover = false
    var body: some View {
        let icon = app.icon ?? WelcomeSites.icon(host: app.id), look = icon.map(WelcomeSites.look)
        // A dark glyph on a dark tile turns light, as in the sidebar.
        let flip = look?.glyphDark == dark
        Button { withAnimation(.spring(duration: 0.3, bounce: 0.4)) { toggle() } } label: {
            WelcomeFavoriteTile(scale: scale, dark: dark, hover: hover, open: on, color: look?.color) {
                Group {
                    if let icon {
                        Image(nsImage: icon).renderingMode(flip ? .template : .original).resizable().interpolation(.high).aspectRatio(contentMode: .fit)
                            .foregroundStyle(dark ? Color.white : .black)
                    } else {
                        // As the sidebar has a site whose icon isn't here yet.
                        Image(systemName: "globe").resizable().aspectRatio(contentMode: .fit).foregroundStyle((dark ? Color.white : .black).opacity(0.5))
                    }
                }
                .frame(width: 16 * scale, height: 16 * scale)
            }
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
        .help(app.name)
        .accessibilityLabel(app.name)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

// MARK: - Privacy

/// Cra's own theme editor, the one Edit Theme Color… opens, with nothing of it redrawn here. It is inline as in the New
/// Space sheet, so only its window's shadow is added.
struct ThemeArt: View {
    let model: WelcomeModel
    var body: some View {
        SpaceStyleEditor(theme: model.theme) { model.pick(theme: $0) }
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(.black).padding(1).shadow(color: .black.opacity(0.22), radius: 14, y: 5))
    }
}

struct PrivacyArt: View {
    let model: WelcomeModel
    let ink: WelcomeInk
    var body: some View {
        VStack(spacing: 16) {
            row(.standard, L10n.tr("Yes, block them."), L10n.tr("Well-known ads and trackers. Rarely breaks a page."))
            row(.strict, L10n.tr("Yes, and be strict."), L10n.tr("Catches more. A page may break now and then."))
            row(.off, L10n.tr("No, I read the ads."), L10n.tr("Pages come as they are."))
        }
    }
    private func row(_ v: WelcomeAdBlocking, _ title: String, _ text: String) -> some View {
        let on = model.host.adBlocking == v, shape = RoundedRectangle(cornerRadius: WelcomeMetrics.rowCorner)
        return Button { model.host.adBlocking = v } label: {
            HStack(spacing: 18) {
                WelcomeRadio(on: on, palette: model.palette, ink: ink)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.system(size: WelcomeMetrics.TypeSize.row, weight: .semibold)).foregroundStyle(ink.title)
                    Text(text).font(.system(size: WelcomeMetrics.TypeSize.small)).foregroundStyle(ink.body)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20).frame(width: 412, height: 74)
            .background(shape.fill(ink.row))
            .overlay(shape.strokeBorder(on ? model.palette.accent : ink.line, lineWidth: on ? 2 : 1))
            .compositingGroup()
            .shadow(color: .black.opacity(0.05), radius: 5, y: 3)
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

// MARK: - Cra Card

/// Cra's member card, the one Settings ▸ Account shows, with Share, Save and Copy under it.
struct CardArt: View {
    let model: WelcomeModel
    let ink: WelcomeInk
    @State private var shareFrom = NSView()
    @Environment(\.welcomeFixedTime) private var fixed
    var body: some View {
        let card = model.card
        VStack(spacing: 22) {
            // Another name is another card: it fades over the last one.
            ZStack { TiltingMemberCard(card: card).id(card.name).transition(.opacity) }
            HStack(spacing: 22) {
                tool("square.and.arrow.up", L10n.tr("Share your card")) {
                    if let img = MemberCardColumn.render(card) { NSSharingServicePicker(items: [img]).show(relativeTo: shareFrom.bounds, of: shareFrom, preferredEdge: .minY) }
                }
                .background { if fixed == nil { ShareAnchor(view: shareFrom) } }
                tool("square.and.arrow.down", L10n.tr("Save your card as a picture")) { MemberCardColumn.save(card) }
                tool("doc.on.doc", L10n.tr("Copy your card")) {
                    if let img = MemberCardColumn.render(card) { NSPasteboard.general.clearContents(); NSPasteboard.general.writeObjects([img]) }
                }
            }
        }
    }
    private func tool(_ symbol: String, _ name: String, _ run: @escaping () -> Void) -> some View {
        Button(action: run) {
            Image(systemName: symbol).font(.system(size: WelcomeMetrics.TypeSize.row, weight: .medium)).foregroundStyle(ink.dark ? .white : model.palette.accent)
                .frame(width: 28, height: 28).contentShape(Rectangle())
        }
        .buttonStyle(.plain).help(name).accessibilityLabel(name)
    }
}

/// Asks whether the Mac account's name is right for the card, and takes another. The card changes when the typing stops
/// for a moment, on Return or Done, or when the field is left; not on each letter.
struct CardNameField: View {
    @Bindable var model: WelcomeModel
    let ink: WelcomeInk
    @State private var editing = false
    @FocusState private var focused: Bool
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: WelcomeMetrics.buttonCorner), accent = ink.dark ? Color.white : model.palette.accent
        VStack(alignment: .leading, spacing: 8) {
            Text(L10n.tr("Is this name right for your card?")).font(.system(size: WelcomeMetrics.TypeSize.small, weight: .medium)).foregroundStyle(ink.body)
            HStack(spacing: 8) {
                if editing {
                    TextField(L10n.tr("Name on your card"), text: $model.typedName, prompt: Text(model.host.macName).foregroundStyle(ink.faint))
                        .textFieldStyle(.plain).foregroundStyle(ink.title)
                        .focused($focused)
                        .onSubmit(finish)
                        .onAppear { focused = true }
                        .onChange(of: focused) { _, now in if !now { finish() } }
                } else {
                    Text(model.typedName).foregroundStyle(ink.title).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                }
                Button(editing ? L10n.tr("Done") : L10n.tr("Change")) { if editing { finish() } else { editing = true } }
                    .buttonStyle(.plain).font(.system(size: WelcomeMetrics.TypeSize.small, weight: .semibold)).foregroundStyle(accent)
                    .accessibilityLabel(editing ? L10n.tr("Done") : L10n.tr("Edit the name on your card"))
            }
            .font(.system(size: WelcomeMetrics.TypeSize.row, weight: .medium))
            .padding(.horizontal, 12).frame(height: WelcomeMetrics.buttonHeight)
            .background(shape.fill(ink.row))
            .overlay(shape.strokeBorder(editing ? accent : ink.line, lineWidth: editing ? 1.5 : 1))
            .contentShape(Rectangle())
            .onTapGesture { if editing { focused = true } else { editing = true } }
        }
        .task(id: model.typedName) {
            guard editing, (try? await Task.sleep(for: .seconds(WelcomeMetrics.Time.typed))) != nil else { return }
            model.showName()
        }
        .onDisappear { model.saveName() }
    }

    private func finish() {
        guard editing else { return }
        editing = false
        model.saveName()
    }
}

private struct ShareAnchor: NSViewRepresentable {
    let view: NSView
    func makeNSView(context: Context) -> NSView { view }
    func updateNSView(_ v: NSView, context: Context) {}
}

// MARK: - First steps

enum WelcomeLesson: Int, CaseIterable {
    case pin, spaces, split, newTab
    var title: String {
        switch self {
        case .pin: L10n.tr("Pin what you'll come back to")
        case .spaces: L10n.tr("A space for each part of life")
        case .split: L10n.tr("Two pages, side by side")
        case .newTab: L10n.tr("Open your first tab")
        }
    }
    var text: String {
        switch self {
        case .pin: L10n.tr("Drag a tab above the line and it stays. Tabs below it tidy themselves away.")
        case .spaces: L10n.tr("Swipe with two fingers on the sidebar to move between them. Each one keeps its own tabs.")
        case .split: L10n.tr("Drag one tab onto another page and they share the window, so you can see both at once.")
        case .newTab: L10n.tr("Press ⌘T, type where you want to go, and press Return. It searches the web too.")
        }
    }
    /// The space it opens on, which has the picked theme.
    var space: Int {
        switch self {
        case .pin: 2
        case .spaces: 0
        case .split: 3
        case .newTab: 1
        }
    }
    /// The little window `p` (0 to 1) of the way through this lesson.
    func state(_ p: Double) -> MiniBrowserState {
        func k(_ a: [(t: Double, v: Double)]) -> Double { WelcomeEase.keys(p, a) }
        switch self {
        case .pin:
            let pin = k([(0.3, 0), (0.5, 1), (1, 1)])
            let y = k([(0.05, 330), (0.24, 257), (0.3, 257), (0.5, 206), (0.62, 206), (0.8, 330)])
            let x = k([(0.05, 300), (0.24, 118), (0.62, 118), (0.8, 330)])
            return MiniBrowserState(space: Double(space), pin: pin, pointer: CGPoint(x: x, y: y))
        case .spaces: return MiniBrowserState(space: k([(0.12, 0), (0.24, 1), (0.42, 1), (0.54, 2), (0.76, 2), (0.96, 0)]))
        case .split: return MiniBrowserState(space: Double(space), split: k([(0.25, 0), (0.42, 1), (0.92, 1), (1, 0)]))
        case .newTab: return MiniBrowserState(space: Double(space), bar: k([(0.14, 0), (0.22, 1), (0.8, 1), (0.88, 0)]), typed: WelcomeEase.part(p, 0.32...0.6))
        }
    }
}

struct BasicsPage: View {
    let model: WelcomeModel
    let ink: WelcomeInk
    /// The lesson a click went to, and when; they follow on from there.
    @State private var base = 0
    @State private var since = Date()
    /// When the C began to wait for its wink: with the page, or at a click on it.
    @State private var winks = Date()
    /// How long after the page comes in it winks.
    private static let wait = 0.4

    /// A click on the C: it winks now, with its sound, unless it already is.
    private func winkAgain() {
        let now = Date().timeIntervalSince(winks) - Self.wait, lead = WelcomeMetrics.Time.replay
        guard now >= CraWink.length else { return }
        winks = Date(timeIntervalSinceNow: lead - Self.wait)
        model.hear(.smile, motionIn: lead)
    }

    var body: some View {
        let long = WelcomeMetrics.Time.lesson, all = WelcomeLesson.allCases
        WelcomeTicker(start: since, still: long * 0.55) { t in
            let i = (base + Int(t / long)) % all.count, p = (t / long).truncatingRemainder(dividingBy: 1)
            ZStack(alignment: .topLeading) {
                model.palette.tint(dark: ink.dark).opacity(0.82)
                VStack(alignment: .leading, spacing: 0) {
                    WelcomeReplay(action: winkAgain) {
                        CraWinkMark(t: t + since.timeIntervalSince(winks) - Self.wait, look: .colour, size: 66)
                    }
                    Text(L10n.tr("You're home.\nHere are the basics."))
                        .font(.system(size: WelcomeMetrics.TypeSize.title, weight: .heavy)).tracking(-1).foregroundStyle(ink.dark ? .white : model.palette.accent)
                        .padding(.top, 20).accessibilityAddTraits(.isHeader)
                    VStack(spacing: 10) {
                        ForEach(all, id: \.self) { l in row(l, open: l.rawValue == i, progress: p) }
                    }
                    .padding(.top, 26)
                    .animation(.spring(duration: WelcomeMetrics.Time.page, bounce: 0.1), value: i)
                    WelcomeButton(title: L10n.tr("Start browsing"), palette: model.palette) { model.host.finish() }.padding(.top, 26)
                }
                .frame(width: 400).frame(height: WelcomeMetrics.window.height).offset(x: 72)
                MiniBrowser(state: all[i].state(p), theme: model.theme, home: all[i].space)
                    .id(i).transition(.opacity)
                    .compositingGroup()
                    .shadow(color: .black.opacity(0.28), radius: 30, y: 16)
                    .offset(x: 548, y: 90)
                    .animation(.easeInOut(duration: WelcomeMetrics.Time.page), value: i)
            }
        }
        .frame(width: WelcomeMetrics.window.width, height: WelcomeMetrics.window.height)
    }

    private func row(_ l: WelcomeLesson, open: Bool, progress: Double) -> some View {
        let shape = RoundedRectangle(cornerRadius: WelcomeMetrics.rowCorner)
        return Button { base = l.rawValue; since = Date() } label: {
            HStack(alignment: .top, spacing: 14) {
                Text("\(l.rawValue + 1)").font(.system(size: WelcomeMetrics.TypeSize.body, weight: .semibold, design: .rounded)).foregroundStyle(ink.faint).frame(width: 12).padding(.top, 1)
                VStack(alignment: .leading, spacing: 6) {
                    Text(l.title).font(.system(size: WelcomeMetrics.TypeSize.row, weight: .semibold)).foregroundStyle(ink.title)
                    if open {
                        Text(l.text).font(.system(size: WelcomeMetrics.TypeSize.body - 1)).foregroundStyle(ink.body)
                            // Always two lines tall, so nothing around the list moves from one step to the next.
                            .lineLimit(2, reservesSpace: true).minimumScaleFactor(0.8).fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(16)
            .background(shape.fill(ink.row.opacity(open ? 1 : 0.6)))
            .overlay(alignment: .bottomLeading) {
                if open { Rectangle().fill(model.palette.accent).frame(width: 400 * progress, height: 3) }
            }
            .clipShape(shape)
            .compositingGroup()
            .shadow(color: .black.opacity(open ? 0.1 : 0), radius: 12, y: 5)
            .contentShape(shape)
        }
        .buttonStyle(.plain)
    }
}
