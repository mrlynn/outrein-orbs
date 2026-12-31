import XCTest
@testable import OrbsLogic

final class PanelInputTests: XCTestCase {
    func testWhitespaceOnlyQuestionIsRejected() {
        XCTAssertNil(PanelInput.question(from: ""))
        XCTAssertNil(PanelInput.question(from: "   "))
        XCTAssertNil(PanelInput.question(from: "\n\t  \n"))
    }

    func testQuestionIsTrimmed() {
        XCTAssertEqual(PanelInput.question(from: "  Help me write a thank you note  "),
                       "Help me write a thank you note")
        XCTAssertEqual(PanelInput.question(from: "\nWren, shorten this\n"), "Wren, shorten this")
    }

    func testTypedSendOnlyWhenIdleOrListening() {
        XCTAssertTrue(PanelInput.canSendTyped(mode: "idle"))
        XCTAssertTrue(PanelInput.canSendTyped(mode: "listening"))
        XCTAssertFalse(PanelInput.canSendTyped(mode: "thinking"))
        XCTAssertFalse(PanelInput.canSendTyped(mode: "answering"))
    }

    func testCopyHiddenUntilTheAnswerIsComplete() {
        XCTAssertFalse(PanelInput.canCopy(answer: "", mode: "idle"))
        XCTAssertFalse(PanelInput.canCopy(answer: "   ", mode: "idle"))
        XCTAssertFalse(PanelInput.canCopy(answer: "A finished answer.", mode: "thinking"))
        XCTAssertFalse(PanelInput.canCopy(answer: "A finished answer.", mode: "answering"))
        XCTAssertFalse(PanelInput.canCopy(answer: "A finished answer.", mode: "listening"))
        XCTAssertTrue(PanelInput.canCopy(answer: "A finished answer.", mode: "idle"))
    }

    func testCopyTextIsThePlainAnswer() {
        XCTAssertEqual(PanelInput.copyText(from: "  Hello from Wren.\n"), "Hello from Wren.")
        XCTAssertEqual(PanelInput.copyText(from: "Line one\nLine two"), "Line one\nLine two")
    }

    func testTypedTurnDoesNotListenAgain() {
        XCTAssertTrue(PanelInput.listenAgainAfterAnswer(handsFree: true, askedByTyping: false))
        XCTAssertFalse(PanelInput.listenAgainAfterAnswer(handsFree: true, askedByTyping: true))
        XCTAssertFalse(PanelInput.listenAgainAfterAnswer(handsFree: false, askedByTyping: false))
        XCTAssertFalse(PanelInput.listenAgainAfterAnswer(handsFree: false, askedByTyping: true))
    }
}
