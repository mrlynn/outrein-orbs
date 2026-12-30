import AVFoundation

/// Reads answers out loud, on this Mac only. Uses the natural voice when Outrein has it,
/// and a voice built into the Mac when it doesn't.
@MainActor
final class Speaker: NSObject, AVSpeechSynthesizerDelegate, AVAudioPlayerDelegate {
    /// Called when everything handed over so far has been said.
    var onQuiet: () -> Void = {}
    /// Muting stops the current sentence, and is remembered the next time Orbs opens.
    var isMuted = UserDefaults.standard.bool(forKey: "muted") {
        didSet {
            UserDefaults.standard.set(isMuted, forKey: "muted")
            if isMuted { stop() }
        }
    }
    var volume: Float = 1
    var isTalking: Bool { !line.isEmpty }
    var isSounding: Bool { player?.isPlaying ?? synth.isSpeaking }
    private let natural: NaturalVoice

    /// One piece of an answer, waiting for its turn. `sounds` are made while earlier pieces play.
    private struct Piece { let text: String; let sounds: Task<[Data], Never> }
    private var line: [Piece] = []               // the first one is being said now
    private var turn = 0                         // changes on every stop, so late news is ignored
    private(set) var lastUsedNatural = false

    private let synth = AVSpeechSynthesizer()
    private var player: AVAudioPlayer?           // what is playing now: this,
    private var next: [Data] = []                // the rest of a sentence that came in parts
    private var macWords: AVSpeechUtterance?     // or this
    private var voice = "", backup = ""
    private var hushed = false       // quiet until the next answer
    private var said = 0             // how many letters of this answer were handed over

    init(_ natural: NaturalVoice) {
        self.natural = natural
        super.init()
        synth.delegate = self
    }

    /// Get ready for a new answer, in this voice. `backup` is the Mac voice to use if it isn't there.
    func begin(voice name: String, backup other: String) {
        stop()
        voice = name
        backup = other
        said = 0
        hushed = false
    }

    /// Say no more of this answer.
    func hush() {
        hushed = true
        stop()
    }

    /// Takes the answer so far, and says each sentence as soon as it is complete.
    func follow(_ answer: String, finished: Bool) {
        guard !isMuted else { said = answer.count; return }     // unmuting starts at the next sentence
        let rest = answer.dropFirst(said)
        var end = finished ? rest.endIndex : Self.endOfLastSentence(in: rest)
        if said == 0, end == rest.startIndex { end = Self.endOfOpening(in: rest) }
        let ready = rest.prefix(upTo: end)
        guard !ready.isEmpty else { return }
        said += ready.count
        Self.pieces(of: Self.speakable(String(ready))).forEach(say)
    }

    private func say(_ words: String) {
        guard !isMuted, !hushed, words.contains(where: { $0.isLetter || $0.isNumber }) else { return }
        let before = line.last?.sounds, natural = natural, voice = voice
        let sounds = Task { () -> [Data] in
            _ = await before?.value              // one at a time, in order
            return Task.isCancelled ? [] : await natural.sounds(of: words, in: voice)
        }
        line.append(Piece(text: words, sounds: sounds))
        if line.count == 1 { playFirst() }
    }

    private func playFirst() {
        guard let piece = line.first else { return }
        let mine = turn
        Task {
            next = await piece.sounds.value
            guard mine == turn else { return }
            if playNext() { return }
            lastUsedNatural = false
            player = nil
            let words = AVSpeechUtterance(string: piece.text)
            words.voice = Self.macVoice(named: backup) ?? Self.macVoice(named: voice)
            words.volume = volume
            macWords = words
            synth.speak(words)
        }
    }

    private func playNext() -> Bool {
        guard !next.isEmpty, let new = try? AVAudioPlayer(data: next.removeFirst()) else { return false }
        lastUsedNatural = true
        macWords = nil
        new.delegate = self
        new.volume = volume
        player = new
        return new.play()
    }

    private func finishedFirst() {
        if playNext() { return }
        guard !line.isEmpty else { return }
        line.removeFirst()
        if line.isEmpty { onQuiet() } else { playFirst() }
    }

    func stop() {
        let wasTalking = isTalking
        turn += 1
        line.forEach { $0.sounds.cancel() }
        line = []
        next = []
        player?.stop()
        player = nil
        macWords = nil
        synth.stopSpeaking(at: .immediate)
        if wasTalking { onQuiet() }
    }

    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish words: AVSpeechUtterance) {
        let id = ObjectIdentifier(words)
        Task { @MainActor in if let macWords, ObjectIdentifier(macWords) == id { self.finishedFirst() } }
    }

    nonisolated func audioPlayerDidFinishPlaying(_ p: AVAudioPlayer, successfully ok: Bool) {
        let id = ObjectIdentifier(p)
        Task { @MainActor in if let player, ObjectIdentifier(player) == id { self.finishedFirst() } }
    }

    /// The best installed Mac voice with this name. A downloaded "Karen (Premium)" beats plain Karen.
    static func macVoice(named name: String) -> AVSpeechSynthesisVoice? {
        guard !name.isEmpty else { return nil }
        return AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.name.caseInsensitiveCompare(name) == .orderedSame || $0.name.lowercased().hasPrefix(name.lowercased() + " (") }
            .max { $0.quality.rawValue < $1.quality.rawValue }
    }

    /// A sentence is complete once a space or a new line follows its full stop.
    static func endOfLastSentence(in text: Substring) -> Substring.Index {
        text.range(of: #"([.!?…]["”’)]*\s|\n)"#, options: [.regularExpression, .backwards])?.upperBound ?? text.startIndex
    }

    /// A long first sentence may start at its first comma, so you don't wait for all of it.
    static func endOfOpening(in text: Substring) -> Substring.Index {
        text.range(of: #"^.{24,}?[,;:]\s"#, options: .regularExpression)?.upperBound ?? text.startIndex
    }

    /// Cuts text into sentences, and a very long sentence at a comma or a space, because the
    /// natural voice can only take in so much at once.
    static func pieces(of text: String, longest: Int = 260) -> [String] {
        var out: [String] = []
        var rest = Substring(text)
        while !rest.isEmpty {
            var end = rest.range(of: #"([.!?…]["”’)]*\s+|\n+)"#, options: .regularExpression)?.upperBound ?? rest.endIndex
            if rest.distance(from: rest.startIndex, to: end) > longest {
                let window = rest.prefix(longest)
                end = (window.lastIndex(of: ",") ?? window.lastIndex(of: " ")).map { rest.index(after: $0) } ?? window.endIndex
            }
            let piece = rest[..<end].trimmingCharacters(in: .whitespacesAndNewlines)
            if !piece.isEmpty { out.append(piece) }
            rest = rest[end...]
        }
        return out
    }

    /// Leaves out marks that would be read aloud, like stars and number signs.
    static func speakable(_ s: String) -> String {
        s.replacingOccurrences(of: #"[*`#_>|]+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
