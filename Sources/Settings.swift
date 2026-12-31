import Foundation

/// User choices for Outrein Orbs. One typed store over UserDefaults, using the keys the app already had.
struct SettingsStore {
    static let mutedKey = "muted"
    static let handsFreeKey = "handsFree"
    static let saveChatsKey = "saveChats"
    static let setUpKey = "isSetUp"
    /// Keys copied from the earlier `local.orbs.app` name, if the new store does not already have them.
    static let migratedKeys = [mutedKey, saveChatsKey, handsFreeKey]
    static let oldSuiteName = "local.orbs.app"

    static var standard = SettingsStore(defaults: .standard)

    var defaults: UserDefaults

    init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    /// Voices stay quiet. Default is off, matching `UserDefaults.bool`.
    var isMuted: Bool {
        get { defaults.bool(forKey: Self.mutedKey) }
        nonmutating set { defaults.set(newValue, forKey: Self.mutedKey) }
    }

    /// Birds listen again after they answer. Default is on, matching the earlier menu tick.
    var isHandsFree: Bool {
        get { defaults.object(forKey: Self.handsFreeKey) as? Bool ?? true }
        nonmutating set { defaults.set(newValue, forKey: Self.handsFreeKey) }
    }

    /// Chats appear in Outrein's Recents. Default is on. Fallback mode never saves, whatever this says.
    var isSavingChats: Bool {
        get { defaults.object(forKey: Self.saveChatsKey) as? Bool ?? true }
        nonmutating set { defaults.set(newValue, forKey: Self.saveChatsKey) }
    }

    var isSetUp: Bool {
        get { defaults.bool(forKey: Self.setUpKey) }
        nonmutating set { defaults.set(newValue, forKey: Self.setUpKey) }
    }

    /// Copy choices from the earlier app id, without overwriting anything already saved here.
    static func migrate(from old: UserDefaults?, into defaults: UserDefaults) {
        guard let old else { return }
        for key in migratedKeys where defaults.object(forKey: key) == nil {
            if let value = old.object(forKey: key) { defaults.set(value, forKey: key) }
        }
    }

    static func migrateFromOldSuite(into defaults: UserDefaults = .standard) {
        migrate(from: UserDefaults(suiteName: oldSuiteName), into: defaults)
    }
}

/// What stays in the menu-bar menu, and what moved into Settings.
enum MenuPlan {
    static let keptInMenu = [
        "Show Faces",
        "Hide Orb",
        "Move Orb",
        "Back to Corner",
        "Settings…",
        "About Outrein Orbs",
        "Quit Orbs",
    ]

    static let movedToSettings = [
        "Mute Voices",
        "Hands-Free Chat",
        "Show Chats in Outrein",
        "Change Shortcut…",
        "Change Colors and Birds…",
        "Set Up Orbs…",
    ]

    /// Planned features that must not appear as controls until they ship.
    static let leftOutUntilShipped = [
        "Use Memories from Outrein",
        "Recent Chats",
        "Allow Actions",
        "Check for Updates…",
        "Choose Model",
    ]
}

/// The four Settings panes. Planned features do not get a pane of their own.
enum SettingsPane: String, CaseIterable, Equatable {
    case general, voice, privacy, outrein

    var title: String {
        switch self {
        case .general: "General"
        case .voice: "Voice"
        case .privacy: "Privacy"
        case .outrein: "Outrein"
        }
    }

    var symbol: String {
        switch self {
        case .general: "gearshape"
        case .voice: "waveform"
        case .privacy: "hand.raised"
        case .outrein: "circle.hexagongrid"
        }
    }

    static func named(_ raw: String?) -> SettingsPane {
        SettingsPane(rawValue: raw ?? "") ?? .general
    }
}
