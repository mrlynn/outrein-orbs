import Foundation

/// Rules for typing a question and copying an answer.
/// Kept free of AppKit so the same checks can run in tests.
enum PanelInput {
    /// Trimmed question, or nil when there is nothing to send.
    static func question(from raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// Copy is offered only once the answer is complete and there is text to take.
    static func canCopy(answer: String, mode: String) -> Bool {
        mode == "idle" && !copyText(from: answer).isEmpty
    }

    /// Plain text that Copy puts on the clipboard.
    static func copyText(from answer: String) -> String {
        answer.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// After a typed question, leave the microphone off. The person can type again or press Talk.
    static func listenAgainAfterAnswer(handsFree: Bool, askedByTyping: Bool) -> Bool {
        handsFree && !askedByTyping
    }

    /// A typed question is accepted when the panel is idle, or while the microphone is listening.
    static func canSendTyped(mode: String) -> Bool {
        mode == "idle" || mode == "listening"
    }
}
