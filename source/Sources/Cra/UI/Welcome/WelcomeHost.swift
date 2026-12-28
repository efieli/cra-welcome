import AppKit
import CraCore
import SwiftUI

struct WelcomeBrowser: Identifiable {
    let id, name: String
    let icon: NSImage?
    /// Arc shut down on 22 December 2026. Its data stays on the Mac, so it can still be imported (ImportSource.isAvailable).
    var isArc: Bool { id == "arc" }
}

struct WelcomeProfile: Identifiable {
    let id, name: String
    var on: Bool
}

struct WelcomeApp: Identifiable {
    let id, name: String
    var icon: NSImage?
}

enum WelcomeAdBlocking: CaseIterable { case standard, strict, off }

/// Where the import is: picking a browser here, in the app's own import steps, or over.
enum WelcomeImportPhase { case choosing, details, done }

/// Everything the welcome needs from the app. `CraWelcomeHost` answers it from ImportFlowModel; the views know nothing
/// about the store, so they can be run, filmed and tested without a browser around them.
///
/// Conforming types are `@Observable`: the views redraw from these properties.
@MainActor
protocol WelcomeHost: AnyObject {
    /// Browsers on this Mac with something to bring over.
    var browsers: [WelcomeBrowser] { get }
    var browser: String? { get }
    func pick(browser: String)
    /// The picked browser's profiles, when it has more than one.
    var profiles: [WelcomeProfile] { get }
    func toggle(profile: String)
    /// False while the picked browser is being read.
    var canImport: Bool { get }
    /// Why the picked browser can't be read, and the button that helps.
    var importNote: String? { get }
    var importHelp: (title: String, run: () -> Void)? { get }

    var importPhase: WelcomeImportPhase { get }
    func startImport()
    func skipImport()
    /// The app's own import steps, drawn in the card (928 × 544) while `importPhase` is `.details`.
    var importDetails: AnyView { get }

    /// False when the import already filled the favorites; the step is then left out.
    var offersApps: Bool { get }
    var apps: [WelcomeApp] { get }
    var pickedApps: Set<String> { get }
    func loadApps()
    func toggle(app: String)
    func saveApps()

    func apply(theme: SpaceTheme)
    var adBlocking: WelcomeAdBlocking { get set }

    /// Nil when it can't be offered (Cra already opens links).
    var makeDefaultBrowser: Bool? { get set }
    /// The name on the card while none is typed: this Mac's own account's. It never leaves the Mac.
    var macName: String { get }
    /// The name typed for the card, the one Settings' card has under its pencil. Nil for the Mac's.
    var memberName: String? { get set }
    /// The day on the card.
    var joined: Date { get }
    /// The first steps are done: close the welcome and show the browser.
    func finish()
}
