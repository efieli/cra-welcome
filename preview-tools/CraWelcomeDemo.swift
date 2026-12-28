import AppKit
import SwiftUI
import CraCore
/// Runs the welcome alone, with made-up answers. `-page n` starts on a page.
@main @MainActor final class DemoApp: NSObject, NSApplicationDelegate, NSWindowDelegate {
    static let shared = DemoApp()
    var welcome: WelcomeWindow!
    static func main() { let a = NSApplication.shared; a.delegate = shared; a.setActivationPolicy(.regular); a.run() }
    func applicationDidFinishLaunching(_ n: Notification) {
        SystemAppearance.shared.start()
        let menu = NSMenu(), item = NSMenuItem(), sub = NSMenu()
        sub.addItem(withTitle: "Replay the opening", action: #selector(replay), keyEquivalent: "r").target = self
        sub.addItem(withTitle: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.submenu = sub; menu.addItem(item); NSApp.mainMenu = menu
        replay()
    }
    @objc func replay() {
        welcome?.close(); NSApp.windows.forEach { $0.orderOut(nil) }
        let w = NSWindow(contentRect: .zero, styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        w.isReleasedWhenClosed = false; w.delegate = self; w.title = "Cra"
        welcome = WelcomeWindow(window: w, host: DemoHost())
        let page = UserDefaults.standard.integer(forKey: "page")
        if let p = WelcomePage(rawValue: page), page > 0 { welcome.model.page = p }
        welcome.show(opening: page == 0)
    }
    func windowWillClose(_ n: Notification) { NSApp.terminate(nil) }
}
