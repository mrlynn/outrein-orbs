import XCTest
@testable import OrbsLogic

final class SettingsTests: XCTestCase {
    private var suiteName = ""
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "orbs.settings.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    func testDefaultsMatchTheEarlierMenu() {
        let store = SettingsStore(defaults: defaults)
        XCTAssertFalse(store.isMuted)
        XCTAssertTrue(store.isHandsFree)
        XCTAssertTrue(store.isSavingChats)
        XCTAssertFalse(store.isSetUp)
    }

    func testChoicesAreSavedAndRestored() {
        var store = SettingsStore(defaults: defaults)
        store.isMuted = true
        store.isHandsFree = false
        store.isSavingChats = false
        store.isSetUp = true

        let again = SettingsStore(defaults: defaults)
        XCTAssertTrue(again.isMuted)
        XCTAssertFalse(again.isHandsFree)
        XCTAssertFalse(again.isSavingChats)
        XCTAssertTrue(again.isSetUp)
    }

    func testOldSuiteChoicesAreCopiedWhenTheNewStoreIsEmpty() {
        let oldName = "orbs.settings.old.\(UUID().uuidString)"
        let old = UserDefaults(suiteName: oldName)!
        old.removePersistentDomain(forName: oldName)
        old.set(true, forKey: "muted")
        old.set(false, forKey: "handsFree")
        old.set(false, forKey: "saveChats")

        SettingsStore.migrate(from: old, into: defaults)

        let store = SettingsStore(defaults: defaults)
        XCTAssertTrue(store.isMuted)
        XCTAssertFalse(store.isHandsFree)
        XCTAssertFalse(store.isSavingChats)
        old.removePersistentDomain(forName: oldName)
    }

    func testMigrationDoesNotOverwriteChoicesAlreadySaved() {
        defaults.set(false, forKey: "muted")
        defaults.set(true, forKey: "handsFree")
        defaults.set(true, forKey: "saveChats")

        let oldName = "orbs.settings.old.\(UUID().uuidString)"
        let old = UserDefaults(suiteName: oldName)!
        old.removePersistentDomain(forName: oldName)
        old.set(true, forKey: "muted")
        old.set(false, forKey: "handsFree")
        old.set(false, forKey: "saveChats")

        SettingsStore.migrate(from: old, into: defaults)

        let store = SettingsStore(defaults: defaults)
        XCTAssertFalse(store.isMuted)
        XCTAssertTrue(store.isHandsFree)
        XCTAssertTrue(store.isSavingChats)
        old.removePersistentDomain(forName: oldName)
    }

    func testExistingKeysStayInPlaceSoUsersKeepTheirChoices() {
        XCTAssertEqual(SettingsStore.mutedKey, "muted")
        XCTAssertEqual(SettingsStore.handsFreeKey, "handsFree")
        XCTAssertEqual(SettingsStore.saveChatsKey, "saveChats")
        XCTAssertEqual(SettingsStore.migratedKeys, ["muted", "saveChats", "handsFree"])
    }

    func testMenuKeepsTopActionsSettingsAndQuit() {
        XCTAssertEqual(MenuPlan.keptInMenu, [
            "Show Faces", "Hide Orb", "Move Orb", "Back to Corner",
            "Settings…", "About Outrein Orbs", "Quit Orbs",
        ])
        for title in MenuPlan.movedToSettings {
            XCTAssertFalse(MenuPlan.keptInMenu.contains(title), "\(title) should have moved into Settings")
        }
    }

    func testEveryMovedOptionIsNamedSoNothingIsLost() {
        XCTAssertEqual(MenuPlan.movedToSettings, [
            "Mute Voices",
            "Hands-Free Chat",
            "Show Chats in Outrein",
            "Change Shortcut…",
            "Change Colors and Birds…",
            "Set Up Orbs…",
        ])
    }

    func testPlannedFeaturesAreLeftOutUntilTheyShip() {
        for title in MenuPlan.leftOutUntilShipped {
            XCTAssertFalse(MenuPlan.keptInMenu.contains(title))
            XCTAssertFalse(MenuPlan.movedToSettings.contains(title))
        }
        XCTAssertEqual(SettingsPane.allCases.map(\.title), ["General", "Voice", "Privacy", "Outrein"])
        XCTAssertEqual(SettingsPane.named("voice"), .voice)
        XCTAssertEqual(SettingsPane.named("nope"), .general)
    }
}
