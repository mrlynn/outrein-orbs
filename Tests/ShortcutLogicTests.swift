import XCTest
@testable import OrbsLogic

final class ShortcutLogicTests: XCTestCase {
    func testDefaultShortcutAvoidsReservedCombos() {
        XCTAssertEqual(ShortcutChoice.default.displayName, "⌃⇧Space")
        XCTAssertEqual(ShortcutChoice.default.keyCode, 0x31)
        XCTAssertEqual(ShortcutChoice.default.carbonModifiers, (1 << 12) | (1 << 9))
        XCTAssertEqual(ShortcutLogic.validate(.default), .accepted)
        XCTAssertFalse(ShortcutLogic.isReserved(.default))
    }

    func testValidShortcutIsAccepted() {
        let choice = ShortcutChoice(enabled: true, keyCode: 0x0B, carbonModifiers: ShortcutChoice.control | ShortcutChoice.shift) // Control-Shift-B
        XCTAssertEqual(ShortcutLogic.validate(choice), .accepted)
        XCTAssertEqual(ShortcutLogic.apply(proposed: choice, previous: .default, registered: true), .applied(choice))
    }

    func testReservedAndBareShortcutsAreRejected() {
        let optionSpace = ShortcutChoice(enabled: true, keyCode: ShortcutChoice.space, carbonModifiers: ShortcutChoice.option)
        let optionShiftSpace = ShortcutChoice(enabled: true, keyCode: ShortcutChoice.space, carbonModifiers: ShortcutChoice.option | ShortcutChoice.shift)
        let commandSpace = ShortcutChoice(enabled: true, keyCode: ShortcutChoice.space, carbonModifiers: ShortcutChoice.command)
        let spotlightFinder = ShortcutChoice(enabled: true, keyCode: ShortcutChoice.space, carbonModifiers: ShortcutChoice.option | ShortcutChoice.command)
        let controlSpace = ShortcutChoice(enabled: true, keyCode: ShortcutChoice.space, carbonModifiers: ShortcutChoice.control)
        let controlOptionSpace = ShortcutChoice(enabled: true, keyCode: ShortcutChoice.space, carbonModifiers: ShortcutChoice.control | ShortcutChoice.option)
        let voiceOver = ShortcutChoice(enabled: true, keyCode: 0x0B, carbonModifiers: ShortcutChoice.control | ShortcutChoice.option)
        let screenshot = ShortcutChoice(enabled: true, keyCode: ShortcutChoice.three, carbonModifiers: ShortcutChoice.command | ShortcutChoice.shift)
        let bare = ShortcutChoice(enabled: true, keyCode: ShortcutChoice.space, carbonModifiers: 0)

        for choice in [optionSpace, optionShiftSpace, commandSpace, spotlightFinder, controlSpace, controlOptionSpace, voiceOver, screenshot, bare] {
            if case .rejected = ShortcutLogic.validate(choice) { continue }
            XCTFail("\(choice.displayName) should be rejected")
        }
    }

    func testFailedRegistrationKeepsThePreviousShortcut() {
        let proposed = ShortcutChoice(enabled: true, keyCode: 0x0B, carbonModifiers: ShortcutChoice.control | ShortcutChoice.shift)
        let change = ShortcutLogic.apply(proposed: proposed, previous: .default, registered: false)
        XCTAssertEqual(change, .keptPrevious(.default, note: "Shortcut ⌃⇧B is already used"))
    }

    func testRejectedChangeKeepsThePreviousShortcut() {
        let proposed = ShortcutChoice(enabled: true, keyCode: ShortcutChoice.space, carbonModifiers: ShortcutChoice.option)
        let change = ShortcutLogic.apply(proposed: proposed, previous: .default, registered: true)
        XCTAssertEqual(change, .keptPrevious(.default, note: "That shortcut is already used by the Mac or another app"))
    }

    func testTurningTheShortcutOffIsAccepted() {
        let off = ShortcutChoice(enabled: false, keyCode: ShortcutChoice.default.keyCode, carbonModifiers: ShortcutChoice.default.carbonModifiers)
        XCTAssertEqual(ShortcutLogic.validate(off), .accepted)
        XCTAssertEqual(ShortcutLogic.apply(proposed: off, previous: .default, registered: false), .turnedOff)
        XCTAssertNil(ShortcutLogic.menuNote(choice: off, registered: false, takenByAnotherApp: false))
    }

    func testPressHidesAnOpenPanelAndOtherwiseSummons() {
        XCTAssertEqual(ShortcutLogic.press(panelShown: true), .hidePanel)
        XCTAssertEqual(ShortcutLogic.press(panelShown: false), .summon)
    }

    func testTakenShortcutGetsAQuietMenuNote() {
        XCTAssertNil(ShortcutLogic.menuNote(choice: .default, registered: true, takenByAnotherApp: false))
        XCTAssertEqual(ShortcutLogic.menuNote(choice: .default, registered: true, takenByAnotherApp: true),
                       "Shortcut ⌃⇧Space is already used")
        XCTAssertEqual(ShortcutLogic.menuNote(choice: .default, registered: false, takenByAnotherApp: true),
                       "Shortcut ⌃⇧Space could not be used")
    }

    func testPanelHintNamesTheShortcut() {
        XCTAssertEqual(ShortcutChoice.default.panelHint, "Control-Shift-Space from any app")
        XCTAssertEqual(ShortcutChoice.default.spokenName, "Control-Shift Space")
    }

    func testShortcutChoiceIsSavedAndRestored() {
        let defaults = UserDefaults(suiteName: "orbs.shortcut.tests")!
        defaults.removePersistentDomain(forName: "orbs.shortcut.tests")
        XCTAssertEqual(ShortcutLogic.load(from: defaults), .default)

        let chosen = ShortcutChoice(enabled: true, keyCode: 0x0B, carbonModifiers: ShortcutChoice.control | ShortcutChoice.shift)
        ShortcutLogic.save(chosen, to: defaults)
        XCTAssertEqual(ShortcutLogic.load(from: defaults), chosen)

        let off = ShortcutChoice(enabled: false, keyCode: chosen.keyCode, carbonModifiers: chosen.carbonModifiers)
        ShortcutLogic.save(off, to: defaults)
        XCTAssertEqual(ShortcutLogic.load(from: defaults), off)
        defaults.removePersistentDomain(forName: "orbs.shortcut.tests")
    }
}
