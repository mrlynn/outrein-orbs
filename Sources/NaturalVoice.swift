import Foundation

/// A lifelike voice: Kokoro, a small open model that Outrein downloads and runs on this Mac.
@MainActor
final class NaturalVoice {
    private let outrein: Outrein
    private var restUntil = Date.distantPast     // after a failure, use the Mac's voice for a while

    init(_ outrein: Outrein) { self.outrein = outrein }

    /// The sound of one sentence, or nothing if the Mac's own voice should say it.
    /// Usually that is one sound. Outrein cuts a long sentence into more.
    func sounds(of text: String, in voice: String) async -> [Data] {
        guard !voice.isEmpty, Date() > restUntil else { return [] }
        do {
            try await outrein.open()
            guard !Task.isCancelled else { return [] }
            var sounds: [Data] = []
            for try await news in outrein.send("say", ["text": text, "voice": voice], within: 20).news {
                if let wav = (news["wav"] as? String).flatMap({ Data(base64Encoded: $0) }) { sounds.append(wav) }
            }
            return sounds
        } catch Outrein.Problem.said(let code, _) where code != "failed" {
            return []                            // not downloaded, or still loading: ask again next time
        } catch {
            if !Task.isCancelled { restUntil = Date().addingTimeInterval(60) }
            return []
        }
    }
}
