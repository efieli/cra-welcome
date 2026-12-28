import AppKit
import CraCore
import Observation
import SwiftUI

/// The welcome's answers from the import flow Cra already has. It keeps no copy of anything: every step reads and
/// changes the same ImportFlowModel the import window does.
@MainActor
@Observable
final class CraWelcomeHost: WelcomeHost {
    private let flow: ImportFlowModel
    /// Sites already added, so going back and on again doesn't add them twice.
    @ObservationIgnored private var savedApps: Set<String> = []
    @ObservationIgnored private var saveTheme: Task<Void, Never>?
    private var wantsDefault = false

    init(_ flow: ImportFlowModel) { self.flow = flow }

    // MARK: Import

    var browsers: [WelcomeBrowser] { flow.sources.map { WelcomeBrowser(id: $0.id, name: $0.rawValue, icon: $0.icon) } }
    var browser: String? { flow.source?.id }
    func pick(browser id: String) { if let s = flow.sources.first(where: { $0.id == id }) { flow.select(s) } }

    var profiles: [WelcomeProfile] {
        flow.credentialProfiles.map { WelcomeProfile(id: $0.id, name: $0.name, on: flow.selectedProfiles.contains($0.id)) }
    }
    func toggle(profile: String) { flow.toggleProfile(profile) }
    var canImport: Bool { flow.canContinueFromSource }

    var importNote: String? {
        guard flow.needsFullDiskAccess, let name = flow.source?.rawValue else { return flow.loadError }
        return L10n.tr("macOS keeps \(name)'s data from other apps. Turn on Cra in Full Disk Access, then come back here. If Cra is already on, quit and reopen Cra.")
    }
    var importHelp: (title: String, run: () -> Void)? {
        flow.needsFullDiskAccess ? (L10n.tr("Open Full Disk Access"), { [flow] in flow.openFullDiskAccessSettings() }) : nil
    }

    var importPhase: WelcomeImportPhase {
        switch flow.step {
        case .cover, .defaultBrowser, .privacy, .source: return .choosing
        case .safariExport, .passwordsFile, .unlock, .spaces, .extensions, .progress, .credentialsResult: return .details
        case .pinnedTabs, .personalization, .outro: return .done
        }
    }
    func startImport() { flow.continueFromSource() }
    func skipImport() { flow.skipImport() }
    /// Cra's own steps for exported files, the password prompt, spaces, extensions and progress.
    var importDetails: AnyView { AnyView(ImportFlowView(model: flow)) }

    // MARK: Apps

    var offersApps: Bool { flow.offersPinnedTabs }
    var apps: [WelcomeApp] { flow.pinCandidates.map { WelcomeApp(id: $0.host, name: $0.name, icon: flow.pinIcons[$0.host]) } }
    var pickedApps: Set<String> { flow.selectedPins }
    func loadApps() { flow.loadPinCandidates() }
    func toggle(app: String) { flow.togglePin(app) }
    func saveApps() {
        let picked = flow.selectedPins
        flow.selectedPins = picked.subtracting(savedApps)
        flow.continueFromPinnedTabs()
        savedApps.formUnion(picked)
        flow.selectedPins = picked
    }

    // MARK: Theme and privacy

    func apply(theme: SpaceTheme) {
        // The knob is dragged: only where it rests is saved.
        saveTheme?.cancel()
        saveTheme = Task { [flow] in
            try? await Task.sleep(for: .milliseconds(150))
            if !Task.isCancelled { flow.setTheme(theme) }
        }
    }

    var adBlocking: WelcomeAdBlocking {
        get { flow.blocksAdsStrict ? .strict : flow.blocksAdsStandard ? .standard : .off }
        set {
            switch newValue {
            case .standard: flow.blocksAdsStandard = true
            case .strict: flow.blocksAdsStrict = true
            case .off: flow.blocksAdsStandard = false
            }
        }
    }

    // MARK: The end

    var makeDefaultBrowser: Bool? {
        get { flow.system.isDefaultBrowser ? nil : wantsDefault }
        set { wantsDefault = newValue ?? false }
    }
    var macName: String { NSFullUserName() }
    var memberName: String? {
        get { flow.memberName }
        set { flow.memberName = newValue }
    }
    var joined: Date { MemberCardColumn.joined }

    func finish() {
        guard wantsDefault, !flow.system.isDefaultBrowser else { return flow.finish() }
        Task { [flow] in
            await flow.system.makeDefaultBrowser()
            flow.finish()
        }
    }
}
