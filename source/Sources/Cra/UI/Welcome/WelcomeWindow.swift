import AppKit
import CraCore
import SwiftUI

/// Puts the welcome in a window: a clear one over the whole screen while the blob floats, then the real one in its place.
@MainActor
final class WelcomeWindow {
    /// CRA_CLASSIC_ONBOARDING=1 keeps the onboarding from before the welcome, which its scenarios drive.
    static let isUsed = ProcessInfo.processInfo.environment["CRA_CLASSIC_ONBOARDING"] == nil

    let model: WelcomeModel
    private let window: NSWindow
    private var overlay: NSWindow?
    private var pending: Task<Void, Never>?
    private(set) var music: WelcomeMusic?
    private(set) var smile: WelcomeEffect?

    /// Makes `window` the welcome's: its size, its look and its content.
    init(window: NSWindow, host: any WelcomeHost) {
        self.window = window
        model = WelcomeModel(host: host, page: ReduceMotion.isOn ? .hello : .opening)
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.styleMask.insert(.fullSizeContentView)
        window.isMovableByWindowBackground = false
        window.collectionBehavior.insert(.fullScreenNone)
    }

    /// Smaller than Arc's 1280 × 800 on a screen it doesn't fit.
    private func scale(on screen: NSScreen?) -> CGFloat {
        guard let f = screen?.visibleFrame.size else { return 1 }
        return min(1, (f.width - 40) / WelcomeMetrics.window.width, (f.height - 24) / WelcomeMetrics.window.height)
    }

    /// `opening` false starts on the first page, for a welcome that has played before.
    func show(on screen: NSScreen? = .main, opening: Bool = true) {
        let k = scale(on: screen), size = CGSize(width: WelcomeMetrics.window.width * k, height: WelcomeMetrics.window.height * k)
        let host = NSHostingView(rootView: Scaled(k: k) { WelcomeFlowView(model: model) })
        host.sizingOptions = []
        window.contentView = host
        let area = screen?.visibleFrame ?? NSRect(origin: .zero, size: size)
        let frame = NSRect(x: (area.midX - size.width / 2).rounded(), y: (area.midY - size.height / 2).rounded(), width: size.width, height: size.height)
        window.setFrame(frame, display: false)
        model.started = Date()
        guard opening, model.page == .opening, let screen else {
            if model.page == .opening { model.page = .hello }
            present()
            return
        }
        play(over: screen, window: frame, scale: k)
    }

    private func present() {
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func play(over screen: NSScreen, window frame: NSRect, scale: CGFloat) {
        let o = KeyableWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
        o.isOpaque = false
        o.backgroundColor = .clear
        o.hasShadow = false
        o.isReleasedWhenClosed = false
        o.level = .floating
        o.collectionBehavior = [.canJoinAllSpaces, .stationary]
        o.escape = { [weak self] in self?.model.skipOpening() }
        let model = self.model
        // The window's place in the overlay, whose y runs down.
        let place = CGRect(x: frame.minX - screen.frame.minX, y: screen.frame.maxY - frame.maxY, width: frame.width, height: frame.height)
        let host = NSHostingView(rootView: TimelineView(.animation) { ctx in
            WelcomeOverlayView(t: max(0, ctx.date.timeIntervalSince(model.started)), palette: model.palette, window: place, scale: scale)
        })
        host.sizingOptions = []
        o.contentView = host
        overlay = o
        // Drawn once unseen, so building it doesn't hold up the frame it comes in on.
        window.alphaValue = 0
        window.orderFrontRegardless()
        window.displayIfNeeded()
        window.orderOut(nil)
        // Loaded before the clock starts, so the two run together.
        let music = WelcomeMusic()
        self.music = music
        let smile = WelcomeEffect(.opening)
        self.smile = smile
        model.hush = { [weak music, weak smile] in
            music?.fade(over: $0)
            smile?.fade(over: $0)
        }
        o.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        // First, as waking the sound output can take a moment.
        music.play()
        model.started = Date()
        smile.play(motionIn: WelcomeOpening.Beat.wink)
        pending = Task { @MainActor [weak self] in
            // Polled rather than slept through, so Escape's jump forward is seen.
            while let self, !Task.isCancelled {
                let t = Date().timeIntervalSince(self.model.started)
                if t >= WelcomeOpening.Beat.handOver, !self.window.isVisible {
                    self.overlay?.level = .normal
                    // Its shadow, buttons and C come in over the overlay's own picture of it.
                    self.window.alphaValue = 0
                    self.present()
                    NSAnimationContext.runAnimationGroup({
                        $0.duration = WelcomeOpening.Beat.handedOver - WelcomeOpening.Beat.handOver
                        self.window.animator().alphaValue = 1
                    }, completionHandler: nil)
                }
                if t >= WelcomeOpening.Beat.undim.upperBound { self.dropOverlay(); return }
                try? await Task.sleep(for: .milliseconds(8))
            }
        }
    }

    private func dropOverlay() {
        overlay?.orderOut(nil)
        overlay = nil
    }

    func close() {
        pending?.cancel()
        music?.fade(over: WelcomeMetrics.Time.page)
        smile?.fade(over: WelcomeMetrics.Time.page)
        model.effect?.fade(over: WelcomeMetrics.Time.page)
        dropOverlay()
    }
}

private struct Scaled<Content: View>: View {
    let k: CGFloat
    @ViewBuilder var content: Content
    var body: some View {
        content.scaleEffect(k, anchor: .topLeading)
            .frame(width: WelcomeMetrics.window.width * k, height: WelcomeMetrics.window.height * k, alignment: .topLeading)
            .ignoresSafeArea()
    }
}

/// A borderless window takes no keys unless it says so.
private final class KeyableWindow: NSWindow {
    var escape: () -> Void = {}
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { escape() }
    override func keyDown(with event: NSEvent) { if event.keyCode == 53 { escape() } else { super.keyDown(with: event) } }
}
