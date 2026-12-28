import AVKit
import CraCore
import SwiftUI

enum WelcomePage: Int, CaseIterable { case opening, hello, browser, details, apps, theme, privacy, card, basics }

/// The welcome's own state: which page shows and what it is drawn in.
@MainActor
@Observable
final class WelcomeModel {
    var page: WelcomePage
    private(set) var forward = true
    var palette = WelcomePalette.cra
    /// What the theme editor opens on. The space keeps its own theme until the editor changes it.
    private(set) var theme = SpaceThemeVariants.theme(key: ["#3F6DF5"], intensity: 0.55, noise: 0.15, appearance: "auto")
    /// The opening's clock; the backdrop keeps running on it afterwards, so nothing jumps between pages.
    var started = Date()
    let host: any WelcomeHost
    /// Called as the opening is left, or skipped, with how long its music may take to go.
    @ObservationIgnored var hush: (Double) -> Void = { _ in }
    /// The sound of the C on the page that shows it, last heard.
    @ObservationIgnored private(set) var effect: WelcomeEffect?

    /// What is in the card's name field: the Mac account's name until another is typed.
    var typedName: String
    /// The name on the card. It follows the field once the typing is done, as the nickname and the colours come from it.
    private(set) var cardName: String

    init(host: any WelcomeHost, page: WelcomePage = .opening) {
        self.host = host
        let name = MemberCard.displayName(host.memberName ?? host.macName)
        typedName = name
        cardName = name
        self.page = page
    }

    func go(_ p: WelcomePage) {
        guard p != page else { return }
        if page == .opening { hush(WelcomeMetrics.Time.hush) }
        effect?.fade(over: WelcomeMetrics.Time.page)
        forward = p.rawValue > page.rawValue
        let time = p == .hello ? WelcomeMetrics.Time.split : WelcomeMetrics.Time.page
        withAnimation(ReduceMotion.isOn ? .linear(duration: Design.Motion.hover) : .spring(duration: time, bounce: 0.12)) { page = p }
    }

    /// The kick is heard the first time on each visit, and when the C is clicked; it goes on being seen by itself, and a
    /// sound every few seconds would nag.
    func hear(_ name: WelcomeEffect.Name, motionIn seconds: Double) {
        guard !ReduceMotion.isOn else { return }
        let sound = WelcomeEffect(name)
        effect = sound
        sound.play(motionIn: seconds)
    }

    /// Past the import: the apps, or the theme when the import already filled them.
    func goPastImport() { go(host.offersApps ? .apps : .theme) }

    func pick(theme picked: SpaceTheme) {
        theme = picked
        withAnimation(.easeOut(duration: Design.Motion.hover)) { palette = WelcomePalette(theme: picked) }
        host.apply(theme: theme)
    }

    var card: MemberCard { MemberCard(fullName: cardName, since: host.joined, now: Date()) }

    /// A pause in the typing: the card takes the name, the field stays as it is. An empty field changes nothing yet.
    func showName() {
        guard !typedName.allSatisfy(\.isWhitespace) else { return }
        let name = MemberCard.displayName(typedName)
        guard name != cardName else { return }
        withAnimation(.easeInOut(duration: WelcomeMetrics.Time.page)) { cardName = name }
    }

    /// The typing is over: the name is tidied and saved. An empty field, or the Mac's own name, is no choice.
    func saveName() {
        let mac = MemberCard.displayName(host.macName)
        typedName = typedName.allSatisfy(\.isWhitespace) ? mac : MemberCard.displayName(typedName)
        showName()
        host.memberName = typedName == mac ? nil : typedName
    }

    /// Escape during the opening: straight to its end.
    func skipOpening() {
        guard page == .opening, Date().timeIntervalSince(started) < WelcomeOpening.length else { return }
        started = Date().addingTimeInterval(-WelcomeOpening.length)
        hush(WelcomeMetrics.Time.split)
    }
}

struct WelcomeFlowView: View {
    @Bindable var model: WelcomeModel
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ink = WelcomeInk(dark: scheme == .dark), size = WelcomeMetrics.window
        ZStack(alignment: .topLeading) {
            WelcomeTicker(start: model.started, still: WelcomeOpening.length) { t in
                ZStack {
                    WelcomeBackdrop(palette: model.palette, t: t, glow: model.page == .opening ? WelcomeOpeningView.shade(at: t) : nil)
                    if model.page == .opening {
                        WelcomeOpeningView(t: t, palette: model.palette) { model.go(.hello) }
                            .transition(.opacity.combined(with: .scale(scale: 1.04)))
                    }
                }
            }
            switch model.page {
            case .opening: EmptyView()
            case .hello: HelloPage(model: model, ink: ink).transition(.identity)
            case .basics: BasicsPage(model: model, ink: ink).transition(.opacity)
            case .browser, .details, .apps, .theme, .privacy, .card:
                card(ink)
                    // Its rows are laid out in the card, not in the window, so they come in with it.
                    .geometryGroup()
                    .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 60)), removal: .opacity.combined(with: .offset(y: -30))))
            }
        }
        .frame(width: size.width, height: size.height)
        .clipped()
        .background { Button("") { model.skipOpening() }.keyboardShortcut(.cancelAction).opacity(0).frame(width: 0, height: 0).accessibilityHidden(true) }
        .onChange(of: model.host.importPhase) { _, phase in
            switch phase {
            case .choosing: if model.page == .details { model.go(.browser) }
            case .details: if model.page == .browser { model.go(.details) }
            case .done: if model.page == .browser || model.page == .details { model.goPastImport() }
            }
        }
    }

    /// The floating card. It stays while its pages change; each page's column and art slide past.
    private func card(_ ink: WelcomeInk) -> some View {
        let size = WelcomeMetrics.card, shape = RoundedRectangle(cornerRadius: WelcomeMetrics.cardCorner)
        return ZStack(alignment: .topLeading) {
            ink.ground
            if model.page == .details {
                model.host.importDetails.frame(width: size.width, height: size.height).transition(.opacity)
            } else {
                model.palette.tint(dark: ink.dark)
                Group { art(ink) }
                    .frame(width: size.width - WelcomeMetrics.column, height: size.height)
                    .geometryGroup()
                    .id(model.page)
                    .transition(slide(40))
                    .offset(x: WelcomeMetrics.column)
                WavyPanel(ink: ink, palette: model.palette).frame(width: WelcomeMetrics.column + 4, height: size.height)
                Group { column(ink) }
                    .frame(width: WelcomeMetrics.column - 2 * WelcomeMetrics.inset, height: size.height - 2 * WelcomeMetrics.inset, alignment: .topLeading)
                    .padding(WelcomeMetrics.inset)
                    .id(model.page)
                    .transition(slide(24))
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(shape)
        .compositingGroup()
        .shadow(color: .black.opacity(0.18), radius: 30, y: 14)
        .frame(width: WelcomeMetrics.window.width, height: WelcomeMetrics.window.height)
    }

    private func slide(_ x: CGFloat) -> AnyTransition {
        let d = model.forward ? x : -x
        return .asymmetric(insertion: .opacity.combined(with: .offset(x: d)), removal: .opacity.combined(with: .offset(x: -d)))
    }

    @ViewBuilder private func column(_ ink: WelcomeInk) -> some View {
        let host = model.host, p = model.palette
        switch model.page {
        case .browser:
            StepColumn(title: L10n.tr("Bring your internet with you."),
                       // The note about access takes its place when there is one.
                       lead: host.browsers.contains(where: \.isArc) && host.importNote == nil ? L10n.tr("Arc has shut down, but you can still import from it.") : nil,
                       text: [L10n.tr("Your spaces, tabs, bookmarks, passwords and history can come along, so Cra feels like home from the first tab."),
                              L10n.tr("It is all copied on this Mac. Nothing is uploaded.")], ink: ink, palette: p, back: { model.go(.hello) }) {
                if let note = host.importNote { Text(note).font(.system(size: WelcomeMetrics.TypeSize.small)).foregroundStyle(ink.body).fixedSize(horizontal: false, vertical: true) }
                if let help = host.importHelp { WelcomeButton(title: help.title, palette: p, action: help.run) } else {
                    WelcomeButton(title: L10n.tr("Next"), palette: p, enabled: host.browser != nil && host.canImport) { host.startImport() }
                }
                WelcomeLink(title: L10n.tr("Skip for now"), palette: p, ink: ink) { host.skipImport(); model.goPastImport() }
            }
        case .apps:
            StepColumn(title: L10n.tr("Keep your favorites close."), text: [L10n.tr("Pick the apps you open every day. They stay at the top of your sidebar, one click away.")],
                       ink: ink, palette: p, back: host.importPhase == .done && host.browser != nil ? nil : { model.go(.browser) }) {
                WelcomeButton(title: L10n.tr("Next"), palette: p, enabled: !host.pickedApps.isEmpty) { host.saveApps(); model.go(.theme) }
                WelcomeLink(title: L10n.tr("Skip for now"), palette: p, ink: ink) { model.go(.theme) }
            }
            .onAppear { host.loadApps() }
        case .theme:
            StepColumn(title: L10n.tr("Make it feel like yours."), text: [L10n.tr("Drag the dot to find your color. Every space you make can have its own.")],
                       ink: ink, palette: p, back: host.offersApps ? { model.go(.apps) } : nil) {
                WelcomeButton(title: L10n.tr("Next"), palette: p) { model.go(.privacy) }
                WelcomeLink(title: L10n.tr("Skip for now"), palette: p, ink: ink) { model.go(.privacy) }
            }
        case .privacy:
            StepColumn(title: L10n.tr("Fewer ads. No trackers."), text: [L10n.tr("Cra has an ad blocker built in, so pages load faster and nobody follows you around."), L10n.tr("You can change this any time in Settings.")],
                       ink: ink, palette: p, back: { model.go(.theme) }) {
                WelcomeButton(title: L10n.tr("Next"), palette: p) { model.go(.card) }
            }
        case .card:
            StepColumn(title: L10n.tr("Welcome to Cra."),
                       text: [L10n.tr("Here's your Cra Card. Show it off, or keep it to yourself."), L10n.tr("It was made on this Mac. There is no account behind it.")],
                       ink: ink, palette: p, back: { model.go(.privacy) }) {
                CardNameField(model: model, ink: ink)
                if let on = host.makeDefaultBrowser {
                    Button { host.makeDefaultBrowser = !on } label: {
                        HStack(spacing: 8) {
                            Image(systemName: on ? "checkmark.square.fill" : "square").foregroundStyle(on && !ink.dark ? p.accent : ink.body)
                            Text(L10n.tr("Make Cra my default browser")).foregroundStyle(ink.body)
                        }
                        .font(.system(size: WelcomeMetrics.TypeSize.small)).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                WelcomeButton(title: L10n.tr("Get Started"), palette: p) { model.go(.basics) }
            }
        case .opening, .hello, .details, .basics: EmptyView()
        }
    }

    @ViewBuilder private func art(_ ink: WelcomeInk) -> some View {
        switch model.page {
        case .browser: BrowserArt(model: model, ink: ink)
        case .apps: AppsArt(model: model, ink: ink)
        case .theme: ThemeArt(model: model)
        case .privacy: PrivacyArt(model: model, ink: ink)
        case .card: CardArt(model: model, ink: ink)
        case .opening, .hello, .details, .basics: EmptyView()
        }
    }
}

/// The card's left column: Back, a heavy title, the words, and the buttons at the bottom.
private struct StepColumn<Actions: View>: View {
    let title: String
    /// Said first and stronger than the rest.
    var lead: String?
    let text: [String]
    let ink: WelcomeInk
    let palette: WelcomePalette
    var back: (() -> Void)?
    @ViewBuilder var actions: Actions
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Group {
                if let back { WelcomeLink(title: L10n.tr("Back"), symbol: "arrow.left", palette: palette, ink: ink, action: back) } else { Color.clear }
            }
            .frame(height: 16)
            Text(title)
                .font(.system(size: WelcomeMetrics.TypeSize.title, weight: .heavy)).tracking(-1)
                .foregroundStyle(ink.title).lineSpacing(-3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 14)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 14) {
                if let lead { Text(lead).fontWeight(.semibold).foregroundStyle(ink.title).fixedSize(horizontal: false, vertical: true) }
                ForEach(text, id: \.self) { Text($0).fixedSize(horizontal: false, vertical: true) }
            }
            .font(.system(size: WelcomeMetrics.TypeSize.body)).foregroundStyle(ink.body).lineSpacing(3)
            .padding(.top, 16)
            Spacer(minLength: 0)
            VStack(spacing: 14) { actions }
        }
    }
}

// MARK: - Hello (where Arc asks to sign in)

private struct HelloPage: View {
    let model: WelcomeModel
    let ink: WelcomeInk
    @State private var shown = false
    @State private var arrived = Date()
    /// What the kicks are counted from: the arrival, or a click on the C.
    @State private var kicks = Date()
    @Environment(\.welcomeFixedTime) private var fixed
    var body: some View {
        let half = WelcomeMetrics.window.width / 2, on = shown || fixed != nil
        ZStack(alignment: .topLeading) {
            WelcomeDemoView()
                .frame(width: 1056, height: 655)
                .clipShape(RoundedRectangle(cornerRadius: WelcomeMetrics.browserCorner))
                .compositingGroup()
                .shadow(color: .black.opacity(0.35), radius: 34, y: 18)
                .offset(x: half + 96 + (on ? 0 : 420), y: 73)
                .opacity(on ? 1 : 0)
            ZStack {
                WavyPanel(ink: ink, palette: model.palette)
                VStack(spacing: 0) {
                    WelcomeReplay(action: kickAgain) {
                        WelcomeTicker(start: kicks, still: 0) { t in
                            // Kicks once the page has settled, and again now and then. The accent is too dark on the dark ground.
                            CraKickMark(t: Self.kick(at: t),
                                        color: ink.dark ? Color(hex: CraMarkShape.Segment.blue.hex) : model.palette.accent, size: 64)
                        }
                    }
                    Text(L10n.tr("No account. Just a browser."))
                        .font(.system(size: WelcomeMetrics.TypeSize.hello, weight: .heavy)).tracking(-0.9).foregroundStyle(ink.title)
                        .padding(.top, 24)
                        .accessibilityAddTraits(.isHeader)
                    Text(L10n.tr("There is nothing to sign up for. Cra works the moment you open it, and what you do in it stays with you."))
                        .font(.system(size: WelcomeMetrics.TypeSize.row)).foregroundStyle(ink.body).lineSpacing(3)
                        .multilineTextAlignment(.center).frame(width: 380).padding(.top, 12)
                    VStack(alignment: .leading, spacing: 10) {
                        point("internaldrive", L10n.tr("Everything stays on this Mac"), L10n.tr("Spaces, tabs and passwords are yours alone."))
                        point("hand.raised", L10n.tr("No ads, no trackers"), L10n.tr("Built in. You choose how strict."))
                        point("chevron.left.forwardslash.chevron.right", L10n.tr("Free and open source"), L10n.tr("Anyone can read how it works."))
                    }
                    .padding(.top, 32)
                    WelcomeButton(title: L10n.tr("Set up Cra"), palette: model.palette) { model.go(.browser) }
                        .frame(width: 366).padding(.top, 32)
                }
                .padding(.trailing, 4)
            }
            .frame(width: half + 4, height: WelcomeMetrics.window.height)
            .offset(x: on ? 0 : -half - 8)
        }
        .onAppear {
            withAnimation(ReduceMotion.isOn ? nil : .spring(duration: WelcomeMetrics.Time.split, bounce: 0.1)) { shown = true }
            if fixed == nil { model.hear(.kick, motionIn: WelcomeMetrics.Time.kick - Date().timeIntervalSince(kicks)) }
        }
    }

    /// Seconds into the kick, `t` after `kicks`; below 0 before it.
    private static func kick(at t: Double) -> Double { t.truncatingRemainder(dividingBy: 5) - WelcomeMetrics.Time.kick }

    /// A click on the C: it kicks now, unless it already is.
    private func kickAgain() {
        let now = Self.kick(at: Date().timeIntervalSince(kicks)), lead = WelcomeMetrics.Time.replay
        guard now <= 0 || now >= CraKick.length else { return }
        kicks = Date(timeIntervalSinceNow: lead - WelcomeMetrics.Time.kick)
        model.hear(.kick, motionIn: lead)
    }

    private func point(_ symbol: String, _ title: String, _ text: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: symbol).font(.system(size: WelcomeMetrics.TypeSize.row, weight: .medium)).foregroundStyle(ink.dark ? .white : model.palette.accent).frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: WelcomeMetrics.TypeSize.body, weight: .semibold)).foregroundStyle(ink.title)
                Text(text).font(.system(size: WelcomeMetrics.TypeSize.small)).foregroundStyle(ink.body)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16).frame(width: 366, height: 58)
        .background(RoundedRectangle(cornerRadius: WelcomeMetrics.rowCorner).fill(ink.dark ? ink.row : Color(white: 0.965)))
        .accessibilityElement(children: .combine)
    }
}

/// The film of Cra beside it (resources/brand/welcome/cra-demo.mov), silent and looping.
private struct WelcomeDemoView: View {
    @Environment(\.welcomeFixedTime) private var fixed
    /// Loading it would hold up the page as it slides in.
    @State private var arrived = false
    var body: some View {
        // A picture under it: what shows before the first frame, under Reduce Motion, and if the film is missing.
        GeometryReader { g in
            let k = g.size.width / MiniBrowser.size.width
            MiniBrowser().scaleEffect(k, anchor: .topLeading)
        }
        .overlay {
            if arrived, fixed == nil, !ReduceMotion.isOn, let url = WelcomePictures.url("cra-demo", "mov") { LoopingFilm(url: url) }
        }
        .task {
            try? await Task.sleep(for: .seconds(WelcomeMetrics.Time.split))
            arrived = true
        }
        .accessibilityHidden(true)
    }
}

private struct LoopingFilm: NSViewRepresentable {
    let url: URL
    final class Film: NSView {
        let player = AVQueuePlayer()
        var looper: AVPlayerLooper?
        init(_ url: URL) {
            super.init(frame: .zero)
            let l = AVPlayerLayer(player: player)
            l.videoGravity = .resizeAspectFill
            layer = l
            wantsLayer = true
            player.isMuted = true
            player.preventsDisplaySleepDuringVideoPlayback = false
            looper = AVPlayerLooper(player: player, templateItem: AVPlayerItem(url: url))
            player.play()
        }
        required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }
    }
    func makeNSView(context: Context) -> Film { Film(url) }
    func updateNSView(_ v: Film, context: Context) {}
    static func dismantleNSView(_ v: Film, coordinator: ()) { v.player.pause(); v.looper?.disableLooping() }
}
