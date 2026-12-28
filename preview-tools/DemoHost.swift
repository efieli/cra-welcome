import SwiftUI
import AppKit
import CraCore
/// Made-up answers, so the welcome runs without Cra around it. Nothing is read from this Mac and nothing is saved.
@MainActor @Observable final class DemoHost: WelcomeHost {
    static func icon(_ n: String) -> NSImage? { Bundle.main.url(forResource: n, withExtension: "png", subdirectory: "browsers").flatMap { NSImage(contentsOf: $0) } }
    let browsers = [("arc", "Arc"), ("chrome", "Chrome"), ("firefox", "Firefox")].map { WelcomeBrowser(id: $0.0, name: $0.1, icon: DemoHost.icon($0.0)) }
    var browser: String?
    var profiles: [WelcomeProfile] = []
    var canImport = true
    var importNote: String?
    var importHelp: (title: String, run: () -> Void)?
    var importPhase = WelcomeImportPhase.choosing
    func pick(browser b: String) { browser = b; profiles = b == "chrome" ? [.init(id: "1", name: "Personal", on: true), .init(id: "2", name: "Work", on: true)] : [] }
    func toggle(profile p: String) { if let i = profiles.firstIndex(where: { $0.id == p }) { profiles[i].on.toggle() } }
    func startImport() { importPhase = .details; Task { try? await Task.sleep(for: .seconds(2.6)); importPhase = .done } }
    func skipImport() {}
    var importDetails: AnyView {
        AnyView(VStack(spacing: 14) {
            ProgressView().controlSize(.large)
            Text("Cra's existing import steps appear here").font(.system(size: 22, weight: .heavy))
            Text("Safari export, passwords, spaces, extensions, progress: the same 928 × 544 views, inside this card.").foregroundStyle(.secondary)
        })
    }
    let offersApps = true
    var apps = [("mail.google.com", "Gmail"), ("calendar.google.com", "Calendar"), ("app.slack.com", "Slack"), ("notion.so", "Notion"), ("github.com", "GitHub"),
                ("figma.com", "Figma"), ("youtube.com", "YouTube"), ("open.spotify.com", "Spotify"), ("drive.google.com", "Drive")].map { WelcomeApp(id: $0.0, name: $0.1, icon: nil) }
    var pickedApps: Set<String> = ["mail.google.com", "figma.com"]
    func loadApps() {}
    func toggle(app a: String) { if pickedApps.contains(a) { pickedApps.remove(a) } else { pickedApps.insert(a) } }
    func saveApps() {}
    func apply(theme: SpaceTheme) {}
    var adBlocking = WelcomeAdBlocking.standard
    var makeDefaultBrowser: Bool? = false
    let macName = "Sofia Almeida"
    var memberName: String?
    let joined = Date()
    func finish() { NSApp.terminate(nil) }
}
