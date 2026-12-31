import AppKit

/// The icon at the top of the screen, and its menu.
final class MenuBar: NSObject, NSMenuDelegate {
    var toggleFaces: () -> Void = {}
    var toggleOrb: () -> Void = {}
    var moveOrb: () -> Void = {}
    var backToCorner: () -> Void = {}
    var toggleVoices: () -> Void = {}
    var toggleSaving: () -> Void = {}
    var toggleHandsFree: () -> Void = {}
    var editLook: () -> Void = {}
    var setUp: () -> Void = {}
    var changeShortcut: () -> Void = {}
    /// Asked each time the menu opens, so the words match what is on screen.
    var facesAreShown: () -> Bool = { false }
    var orbIsShown: () -> Bool = { true }
    var isMuted: () -> Bool = { false }
    var isSaving: () -> Bool = { true }
    var isHandsFree: () -> Bool = { false }
    var isAlone: () -> Bool = { false }          // answering without Outrein, so there is nowhere to show chats
    var shortcutReady: () -> Bool = { true }
    var shortcutProblem: () -> String? = { nil }
    var shortcutChoice: () -> ShortcutChoice = { .default }

    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let faces = NSMenuItem(title: "Show Faces", action: #selector(pickFaces), keyEquivalent: "")
    private let orb = NSMenuItem(title: "Hide Orb", action: #selector(pickOrb), keyEquivalent: "")
    private let shortcutNote = NSMenuItem(title: "", action: nil, keyEquivalent: "")

    private let voices = NSMenuItem(title: "Mute Voices", action: #selector(pickVoices), keyEquivalent: "")
    private let handsFree = NSMenuItem(title: "Hands-Free Chat", action: #selector(pickHandsFree), keyEquivalent: "")
    private let saving = NSMenuItem(title: "Show Chats in Outrein", action: #selector(pickSaving), keyEquivalent: "")

    override init() {
        super.init()
        item.button?.image = Self.icon()
        item.button?.toolTip = "Outrein Orbs"

        let menu = NSMenu()
        menu.delegate = self
        shortcutNote.isEnabled = false
        shortcutNote.isHidden = true
        menu.items = [
            faces,
            shortcutNote,
            orb,
            NSMenuItem(title: "Move Orb", action: #selector(pickMove), keyEquivalent: ""),
            NSMenuItem(title: "Back to Corner", action: #selector(pickCorner), keyEquivalent: ""),
            voices,
            handsFree,
            saving,
            .separator(),
            NSMenuItem(title: "Change Shortcut…", action: #selector(pickShortcut), keyEquivalent: ""),
            NSMenuItem(title: "Change Colors and Birds…", action: #selector(pickLook), keyEquivalent: ""),
            NSMenuItem(title: "Set Up Orbs…", action: #selector(pickSetUp), keyEquivalent: ""),
            .separator(),
            NSMenuItem(title: "About Outrein Orbs", action: #selector(pickAbout), keyEquivalent: ""),
            NSMenuItem(title: "Quit Orbs", action: #selector(pickQuit), keyEquivalent: "q"),
        ]
        menu.items.forEach { $0.target = self }
        item.menu = menu
    }

    /// Outrein's pixel Pip cut out of a ball, so it isn't mistaken for Outrein's own menu bar bird.
    private static func icon() -> NSImage {
        let pip = Art.image("menubar.png")
        let icon = NSImage(size: NSSize(width: 20, height: 20), flipped: false) { box in
            NSColor.black.setFill()
            NSBezierPath(ovalIn: box).fill()
            NSGraphicsContext.current?.imageInterpolation = .none     // keep the pixels crisp
            pip?.draw(in: box.insetBy(dx: 1, dy: 1), from: .zero, operation: .destinationOut, fraction: 1)
            return true
        }
        icon.isTemplate = true   // turns black or white to suit the menu bar
        icon.accessibilityDescription = "Outrein Orbs"
        return icon
    }

    @objc private func pickAbout() {
        NSApp.activate()
        NSApp.orderFrontStandardAboutPanel(nil)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        faces.title = facesAreShown() ? "Hide Faces" : "Show Faces"
        let choice = shortcutChoice()
        if shortcutReady(), choice.enabled {
            faces.keyEquivalent = choice.menuKeyEquivalent
            faces.keyEquivalentModifierMask = choice.menuModifierMask
        } else {
            faces.keyEquivalent = ""
            faces.keyEquivalentModifierMask = []
        }
        if let problem = shortcutProblem() {
            shortcutNote.title = problem
            shortcutNote.isHidden = false
        } else {
            shortcutNote.isHidden = true
        }
        orb.title = orbIsShown() ? "Hide Orb" : "Show Orb"
        voices.title = isMuted() ? "Unmute Voices" : "Mute Voices"
        handsFree.state = isHandsFree() ? .on : .off
        saving.isHidden = isAlone()
        saving.state = isSaving() ? .on : .off       // a tick means they are kept there
    }

    @objc private func pickFaces() { toggleFaces() }
    @objc private func pickOrb() { toggleOrb() }
    @objc private func pickMove() { moveOrb() }
    @objc private func pickCorner() { backToCorner() }
    @objc private func pickVoices() { toggleVoices() }
    @objc private func pickHandsFree() { toggleHandsFree() }
    @objc private func pickSaving() { toggleSaving() }
    @objc private func pickShortcut() { changeShortcut() }
    @objc private func pickLook() { editLook() }
    @objc private func pickSetUp() { setUp() }
    @objc private func pickQuit() { NSApp.terminate(nil) }
}
