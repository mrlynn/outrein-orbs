import AppKit
import ServiceManagement
import SwiftUI

/// Live state for the Settings window: stored choices, plus what the rest of the app is doing.
@MainActor
final class SettingsSession: ObservableObject {
    @Published var pane: SettingsPane = .general
    @Published var isMuted = SettingsStore.standard.isMuted
    @Published var isHandsFree = SettingsStore.standard.isHandsFree
    @Published var isSavingChats = SettingsStore.standard.isSavingChats
    @Published var facesAreShown = false
    @Published var orbIsShown = true
    @Published var orbInCorner = true
    @Published var shortcutName = ShortcutChoice.default.displayName
    @Published var shortcutNote: String?
    @Published var launchAtLogin = false
    @Published var loginNeedsApproval = false
    @Published var loginNote: String?
    @Published var birds: [Bird] = []
    @Published var answeringAlone = false
    @Published var chatsCanBeSaved = false
    @Published var connectionLine = "Checking…"
    @Published var engineLine = "Checking…"
    @Published var modelLine = "Checking…"

    var onMute: (Bool) -> Void = { _ in }
    var onHandsFree: (Bool) -> Void = { _ in }
    var onSaving: (Bool) -> Void = { _ in }
    var onShowFaces: () -> Void = {}
    var onMoveOrb: () -> Void = {}
    var onBackToCorner: () -> Void = {}
    var onChangeShortcut: () -> Void = {}
    var onEditLook: () -> Void = {}
    var onSetUp: () -> Void = {}
    var snapshot: () -> SettingsSnapshot = { SettingsSnapshot() }
    var refreshConnection: () async -> ConnectionSnapshot = { ConnectionSnapshot() }

    func refresh() {
        let now = snapshot()
        isMuted = SettingsStore.standard.isMuted
        isHandsFree = SettingsStore.standard.isHandsFree
        isSavingChats = SettingsStore.standard.isSavingChats
        facesAreShown = now.facesAreShown
        orbIsShown = now.orbIsShown
        orbInCorner = now.orbInCorner
        shortcutName = now.shortcut.enabled ? now.shortcut.displayName : "Off"
        shortcutNote = now.shortcutNote
        birds = now.birds
        answeringAlone = now.answeringAlone
        chatsCanBeSaved = !now.answeringAlone
        refreshLogin()
        Task { await loadConnection() }
    }

    func refreshLogin() {
        let status = SMAppService.mainApp.status
        launchAtLogin = status == .enabled
        loginNeedsApproval = status == .requiresApproval
        if status == .requiresApproval {
            loginNote = "macOS needs you to allow Outrein Orbs in Login Items."
        } else if status != .notFound {
            loginNote = nil
        }
    }

    func setMuted(_ value: Bool) {
        isMuted = value
        onMute(value)
    }

    func setHandsFree(_ value: Bool) {
        isHandsFree = value
        onHandsFree(value)
    }

    func setSaving(_ value: Bool) {
        isSavingChats = value
        onSaving(value)
    }

    func setLaunchAtLogin(_ wanted: Bool) {
        do {
            if wanted {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            loginNote = nil
        } catch {
            loginNote = "Open at Login needs Outrein Orbs in Applications. \(error.localizedDescription)"
        }
        let kept = loginNote
        refreshLogin()
        if kept != nil, SMAppService.mainApp.status == .notFound { loginNote = kept }
    }

    func openLoginItems() {
        SMAppService.openSystemSettingsLoginItems()
    }

    private func loadConnection() async {
        let now = await refreshConnection()
        answeringAlone = now.answeringAlone
        chatsCanBeSaved = now.chatsCanBeSaved
        connectionLine = now.connectionLine
        engineLine = now.engineLine
        modelLine = now.modelLine
    }
}

struct SettingsSnapshot {
    var facesAreShown = false
    var orbIsShown = true
    var orbInCorner = true
    var shortcut = ShortcutChoice.default
    var shortcutNote: String?
    var birds: [Bird] = []
    var answeringAlone = false
}

struct ConnectionSnapshot {
    var answeringAlone = false
    var chatsCanBeSaved = false
    var connectionLine = "Not connected yet. Ask a bird, or open Set Up Orbs."
    var engineLine = "Orbs looks for Outrein first, then uses its own engine."
    var modelLine = Engine.suggestion().label
}

/// A toolbar-tab Settings window, hosted in AppKit because Orbs is an AppKit accessory app.
@MainActor
final class SettingsWindow: NSObject, NSWindowDelegate, NSToolbarDelegate {
    let session: SettingsSession
    private var window: NSWindow?
    private var hosts: [SettingsPane: NSHostingController<SettingsPaneView>] = [:]

    init(session: SettingsSession) {
        self.session = session
        super.init()
    }

    func show(_ pane: SettingsPane = .general) {
        if window == nil { build() }
        session.pane = pane
        session.refresh()
        select(pane)
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }

    func windowDidBecomeKey(_ notification: Notification) {
        session.refresh()
    }

    private func build() {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 560, height: 540),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable],
                              backing: .buffered, defer: false)
        window.title = SettingsPane.general.title
        window.toolbarStyle = .preference
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.minSize = NSSize(width: 520, height: 460)
        window.setAccessibilityLabel("Outrein Orbs Settings")

        let toolbar = NSToolbar(identifier: "OutreinOrbsSettings")
        toolbar.delegate = self
        toolbar.displayMode = .iconAndLabel
        toolbar.allowsUserCustomization = false
        toolbar.autosavesConfiguration = false
        window.toolbar = toolbar

        for pane in SettingsPane.allCases {
            let host = NSHostingController(rootView: SettingsPaneView(session: session, pane: pane))
            host.sizingOptions = []
            hosts[pane] = host
        }

        window.center()
        self.window = window
        select(.general)
    }

    private func select(_ pane: SettingsPane) {
        session.pane = pane
        window?.title = pane.title
        window?.toolbar?.selectedItemIdentifier = NSToolbarItem.Identifier(pane.rawValue)
        if let host = hosts[pane] {
            window?.contentViewController = host
            window?.setContentSize(NSSize(width: 560, height: 540))
        }
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        SettingsPane.allCases.map { NSToolbarItem.Identifier($0.rawValue) }
    }

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        toolbarAllowedItemIdentifiers(toolbar)
    }

    func toolbarSelectableItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        toolbarAllowedItemIdentifiers(toolbar)
    }

    func toolbar(_ toolbar: NSToolbar, itemForItemIdentifier identifier: NSToolbarItem.Identifier,
                 willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
        guard let pane = SettingsPane(rawValue: identifier.rawValue) else { return nil }
        let item = NSToolbarItem(itemIdentifier: identifier)
        item.label = pane.title
        item.paletteLabel = pane.title
        item.image = NSImage(systemSymbolName: pane.symbol, accessibilityDescription: pane.title)
        item.target = self
        item.action = #selector(pickPane(_:))
        item.toolTip = pane.title
        return item
    }

    @objc private func pickPane(_ sender: NSToolbarItem) {
        guard let pane = SettingsPane(rawValue: sender.itemIdentifier.rawValue) else { return }
        select(pane)
    }
}

struct SettingsPaneView: View {
    @ObservedObject var session: SettingsSession
    let pane: SettingsPane

    var body: some View {
        ScrollView {
            Group {
                switch pane {
                case .general: GeneralPane(session: session)
                case .voice: VoicePane(session: session)
                case .privacy: PrivacyPane(session: session)
                case .outrein: OutreinPane(session: session)
                }
            }
            .formStyle(.grouped)
        }
        .frame(minWidth: 520, minHeight: 420)
        .tint(.evergreen)
    }
}

private struct GeneralPane: View {
    @ObservedObject var session: SettingsSession

    var body: some View {
        Form {
            Section("Summon") {
                LabeledContent("Shortcut") {
                    Text(session.shortcutName)
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("Current shortcut \(session.shortcutName)")
                }
                if let note = session.shortcutNote {
                    Text(note).font(.callout).foregroundStyle(.secondary)
                }
                Button("Change Shortcut…") { session.onChangeShortcut() }
                    .accessibilityLabel("Change the shortcut that summons Orbs")
            }
            Section("Orb") {
                LabeledContent("Place") {
                    Text(session.orbInCorner ? "Bottom right corner" : "Where you left it")
                        .foregroundStyle(.secondary)
                }
                HStack {
                    Button(session.facesAreShown ? "Hide Faces" : "Show Faces") { session.onShowFaces() }
                        .accessibilityLabel(session.facesAreShown ? "Hide the birds" : "Show the birds")
                    Button("Move Orb") { session.onMoveOrb() }
                        .accessibilityLabel("Move the orb")
                    Button("Back to Corner") { session.onBackToCorner() }
                        .accessibilityLabel("Move the orb back to the corner")
                }
            }
            Section("Open") {
                Toggle("Open at Login", isOn: Binding(
                    get: { session.launchAtLogin },
                    set: { session.setLaunchAtLogin($0) }
                ))
                .accessibilityLabel("Open Outrein Orbs at login")
                if let note = session.loginNote {
                    Text(note).font(.callout).foregroundStyle(.secondary)
                }
                if session.loginNeedsApproval {
                    Button("Open Login Items…") { session.openLoginItems() }
                        .accessibilityLabel("Open Login Items in System Settings")
                }
            }
        }
    }
}

private struct VoicePane: View {
    @ObservedObject var session: SettingsSession

    var body: some View {
        Form {
            Section("Voices") {
                Toggle("Mute Voices", isOn: Binding(
                    get: { session.isMuted },
                    set: { session.setMuted($0) }
                ))
                .accessibilityLabel("Mute the birds' voices")
                Text("Answers still appear in the panel. Orbs remembers this choice.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Section("Hands-Free Chat") {
                Toggle("Hands-Free Chat", isOn: Binding(
                    get: { session.isHandsFree },
                    set: { session.setHandsFree($0) }
                ))
                .accessibilityLabel("Hands-free chat")
                Text("When this is on, a bird answers when you pause, then listens again. Turn it off in a noisy room.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Section("Each bird") {
                if session.birds.isEmpty {
                    Text("The birds appear here once the panel has loaded.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(session.birds, id: \.name) { bird in
                        LabeledContent(bird.name) {
                            Text(voiceLine(bird))
                                .foregroundStyle(.secondary)
                                .accessibilityLabel("\(bird.name) uses \(bird.voice), or \(bird.macVoice) if that isn't available")
                        }
                    }
                }
                Text("Voices are chosen in the look file, with the colors and jobs.")
                    .font(.callout).foregroundStyle(.secondary)
                Button("Change Colors and Birds…") { session.onEditLook() }
                    .accessibilityLabel("Show the file that sets colors, faces, voices and jobs")
            }
        }
    }

    private func voiceLine(_ bird: Bird) -> String {
        if bird.macVoice.isEmpty { return bird.voice }
        return "\(bird.voice), or \(bird.macVoice)"
    }
}

private struct PrivacyPane: View {
    @ObservedObject var session: SettingsSession

    var body: some View {
        Form {
            Section("On this Mac") {
                Text("Your voice, questions and answers stay on this Mac. Speech is turned into words here, and the model that answers runs here. Nothing is sent to a cloud service.")
                    .fixedSize(horizontal: false, vertical: true)
            }
            Section("Microphone") {
                Text("The microphone is only on after you press Talk, or after a bird has spoken to you, and only while the panel is open. The panel says when it is listening, and your Mac shows its orange microphone dot. Hiding the panel turns the microphone off.")
                    .fixedSize(horizontal: false, vertical: true)
            }
            Section("Chats") {
                if session.chatsCanBeSaved {
                    Toggle("Show Chats in Outrein", isOn: Binding(
                        get: { session.isSavingChats },
                        set: { session.setSaving($0) }
                    ))
                    .accessibilityLabel("Show chats in Outrein")
                    Text("When this is on, chats with the birds are kept in Outrein, under Recents. When it is off, new chats are never saved. Chats already in Outrein stay there until you delete them.")
                        .font(.callout).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else if session.answeringAlone {
                    Text("Orbs is answering with its own engine, so chats are never saved.")
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("Chats are kept in Outrein only while Outrein is answering. Until then, chats are never saved.")
                        .fixedSize(horizontal: false, vertical: true)
                    Toggle("Show Chats in Outrein", isOn: Binding(
                        get: { session.isSavingChats },
                        set: { session.setSaving($0) }
                    ))
                    .accessibilityLabel("Show chats in Outrein")
                }
            }
        }
    }
}

private struct OutreinPane: View {
    @ObservedObject var session: SettingsSession

    var body: some View {
        Form {
            Section("Connection") {
                LabeledContent("Status") {
                    Text(session.connectionLine)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.trailing)
                }
                LabeledContent("Answering") {
                    Text(session.engineLine).foregroundStyle(.secondary)
                }
                LabeledContent("Model") {
                    Text(session.modelLine).foregroundStyle(.secondary)
                }
            }
            Section("Setup") {
                Text("Set Up Orbs checks the model, speech recognition and the microphone, and downloads what is missing.")
                    .font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Set Up Orbs…") { session.onSetUp() }
                    .accessibilityLabel("Open the setup window")
            }
        }
    }
}
