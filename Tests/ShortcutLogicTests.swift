import XCTest
@testable import OrbsLogic

final class ShortcutLogicTests: XCTestCase {
    func testDefaultShortcutDoesNotClashWithOptionSpace() {
        XCTAssertEqual(ShortcutLogic.displayName, "⌥⇧Space")
        XCTAssertEqual(ShortcutLogic.keyCode, 0x31)
        XCTAssertEqual(ShortcutLogic.carbonModifiers, (1 << 11) | (1 << 9))
        XCTAssertNotEqual(ShortcutLogic.carbonModifiers, 1 << 11) // Option alone is Outrein's Quick Ask
    }

    func testPressHidesAnOpenPanelAndOtherwiseSummons() {
        XCTAssertEqual(ShortcutLogic.press(panelShown: true), .hidePanel)
        XCTAssertEqual(ShortcutLogic.press(panelShown: false), .summon)
    }

    func testTakenShortcutGetsAQuietMenuNote() {
        XCTAssertNil(ShortcutLogic.menuNote(registered: true, takenByAnotherApp: false))
        XCTAssertEqual(ShortcutLogic.menuNote(registered: true, takenByAnotherApp: true),
                       "Shortcut ⌥⇧Space is already used")
        XCTAssertEqual(ShortcutLogic.menuNote(registered: false, takenByAnotherApp: true),
                       "Shortcut ⌥⇧Space could not be used")
    }

    func testPanelHintNamesTheShortcut() {
        XCTAssertEqual(ShortcutLogic.panelHint, "Option-Shift-Space from any app")
        XCTAssertEqual(ShortcutLogic.spokenName, "Option Shift Space")
    }
}
