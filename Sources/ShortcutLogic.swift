import Foundation

/// One global shortcut: a key, Carbon modifiers, and whether it is on.
struct ShortcutChoice: Equatable {
    var enabled: Bool
    var keyCode: UInt32
    var carbonModifiers: UInt32

    static let command: UInt32 = 1 << 8
    static let shift: UInt32 = 1 << 9
    static let option: UInt32 = 1 << 11
    static let control: UInt32 = 1 << 12

    static let space: UInt32 = 0x31
    static let three: UInt32 = 0x14
    static let four: UInt32 = 0x15
    static let five: UInt32 = 0x17

    /// Control-Shift-Space. Space is easy to reach, and this combo stays clear of the reserved shortcuts.
    static let `default` = ShortcutChoice(enabled: true, keyCode: space, carbonModifiers: control | shift)

    var displayName: String {
        guard enabled else { return "Off" }
        return Self.modifierGlyphs(carbonModifiers) + Self.keyName(keyCode)
    }

    var spokenName: String {
        guard enabled else { return "Off" }
        return Self.modifierWords(carbonModifiers) + " " + Self.keyName(keyCode)
    }

    var panelHint: String {
        enabled ? "\(Self.modifierWords(carbonModifiers))-\(Self.keyName(keyCode)) from any app" : ""
    }

    static func modifierGlyphs(_ modifiers: UInt32) -> String {
        var text = ""
        if modifiers & control != 0 { text += "⌃" }
        if modifiers & option != 0 { text += "⌥" }
        if modifiers & shift != 0 { text += "⇧" }
        if modifiers & command != 0 { text += "⌘" }
        return text
    }

    static func modifierWords(_ modifiers: UInt32) -> String {
        var parts: [String] = []
        if modifiers & control != 0 { parts.append("Control") }
        if modifiers & option != 0 { parts.append("Option") }
        if modifiers & shift != 0 { parts.append("Shift") }
        if modifiers & command != 0 { parts.append("Command") }
        return parts.joined(separator: "-")
    }

    static func keyName(_ keyCode: UInt32) -> String {
        switch keyCode {
        case space: return "Space"
        case three: return "3"
        case four: return "4"
        case five: return "5"
        case 0x00: return "A"
        case 0x0B: return "B"
        case 0x08: return "C"
        case 0x02: return "D"
        case 0x0E: return "E"
        case 0x03: return "F"
        case 0x05: return "G"
        case 0x04: return "H"
        case 0x22: return "I"
        case 0x26: return "J"
        case 0x28: return "K"
        case 0x25: return "L"
        case 0x2E: return "M"
        case 0x2D: return "N"
        case 0x1F: return "O"
        case 0x23: return "P"
        case 0x0C: return "Q"
        case 0x0F: return "R"
        case 0x01: return "S"
        case 0x11: return "T"
        case 0x20: return "U"
        case 0x09: return "V"
        case 0x0D: return "W"
        case 0x07: return "X"
        case 0x10: return "Y"
        case 0x06: return "Z"
        default: return "Key"
        }
    }
}

/// Rules for the global shortcut. Kept free of AppKit so tests can run them.
enum ShortcutLogic {
    enum Press: Equatable {
        case hidePanel
        case summon
    }

    enum Verdict: Equatable {
        case accepted
        case rejected(String)
    }

    enum Change: Equatable {
        case applied(ShortcutChoice)
        case turnedOff
        case keptPrevious(ShortcutChoice, note: String)
    }

    /// A second press puts the panel away. The first press brings the orb and panel back.
    static func press(panelShown: Bool) -> Press {
        panelShown ? .hidePanel : .summon
    }

    /// Reject bare keys and the shortcuts the Mac or other apps already rely on.
    static func validate(_ choice: ShortcutChoice) -> Verdict {
        if !choice.enabled { return .accepted }
        if choice.carbonModifiers == 0 {
            return .rejected("Add Control, Option, Shift, or Command")
        }
        if isReserved(choice) {
            return .rejected("That shortcut is already used by the Mac or another app")
        }
        return .accepted
    }

    static func isReserved(_ choice: ShortcutChoice) -> Bool {
        let mods = choice.carbonModifiers
        let key = choice.keyCode
        let option = ShortcutChoice.option
        let shift = ShortcutChoice.shift
        let command = ShortcutChoice.command
        let control = ShortcutChoice.control

        if key == ShortcutChoice.space {
            if mods == option { return true }                         // Outrein Quick Ask
            if mods == (option | shift) { return true }               // already taken on some Macs
            if mods == command { return true }                        // Spotlight
            if mods == (option | command) { return true }             // Finder search
            if mods == control { return true }                        // input sources
            if mods == (control | option) { return true }             // input sources
        }
        if mods & control != 0, mods & option != 0 { return true }    // VoiceOver
        if key == ShortcutChoice.three || key == ShortcutChoice.four || key == ShortcutChoice.five,
           mods == (command | shift) { return true }                  // screenshots
        return false
    }

    /// Apply a recorded choice. A failed registration keeps the previous working shortcut.
    static func apply(proposed: ShortcutChoice, previous: ShortcutChoice, registered: Bool) -> Change {
        switch validate(proposed) {
        case .rejected(let reason):
            return .keptPrevious(previous, note: reason)
        case .accepted:
            if !proposed.enabled { return .turnedOff }
            if registered { return .applied(proposed) }
            return .keptPrevious(previous, note: "Shortcut \(proposed.displayName) is already used")
        }
    }

    /// Quiet menu line when the shortcut cannot be owned, or cannot be registered at all.
    static func menuNote(choice: ShortcutChoice, registered: Bool, takenByAnotherApp: Bool) -> String? {
        guard choice.enabled else { return nil }
        if !registered { return "Shortcut \(choice.displayName) could not be used" }
        if takenByAnotherApp { return "Shortcut \(choice.displayName) is already used" }
        return nil
    }

    static func load(from defaults: UserDefaults) -> ShortcutChoice {
        guard defaults.object(forKey: "shortcutEnabled") != nil else { return .default }
        let enabled = defaults.bool(forKey: "shortcutEnabled")
        let choice = ShortcutChoice(enabled: enabled,
                                    keyCode: UInt32(defaults.integer(forKey: "shortcutKeyCode")),
                                    carbonModifiers: UInt32(defaults.integer(forKey: "shortcutModifiers")))
        if case .rejected = validate(choice) { return .default }
        return choice
    }

    static func save(_ choice: ShortcutChoice, to defaults: UserDefaults) {
        defaults.set(choice.enabled, forKey: "shortcutEnabled")
        defaults.set(Int(choice.keyCode), forKey: "shortcutKeyCode")
        defaults.set(Int(choice.carbonModifiers), forKey: "shortcutModifiers")
    }
}
