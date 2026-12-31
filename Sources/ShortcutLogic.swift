import Foundation

/// Rules for the global shortcut. Kept free of AppKit so tests can run them.
enum ShortcutLogic {
    /// Option-Shift-Space. Outrein's Quick Ask uses Option-Space, so this stays clear of it.
    static let displayName = "⌥⇧Space"
    static let spokenName = "Option Shift Space"
    /// Carbon virtual key code for the space bar.
    static let keyCode: UInt32 = 0x31
    /// Carbon `optionKey` | `shiftKey`.
    static let carbonModifiers: UInt32 = (1 << 11) | (1 << 9)

    enum Press: Equatable {
        case hidePanel
        case summon
    }

    /// A second press puts the panel away. The first press brings the orb and panel back.
    static func press(panelShown: Bool) -> Press {
        panelShown ? .hidePanel : .summon
    }

    /// Quiet menu line when the shortcut cannot be owned, or cannot be registered at all.
    static func menuNote(registered: Bool, takenByAnotherApp: Bool) -> String? {
        if !registered { return "Shortcut \(displayName) could not be used" }
        if takenByAnotherApp { return "Shortcut \(displayName) is already used" }
        return nil
    }

    /// Short hint shown on the panel.
    static var panelHint: String { "Option-Shift-Space from any app" }
}
