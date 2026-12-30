import Foundation

/// One bird, as described in panel.html under "WHO IS IN THE PANEL".
struct Bird {
    let name: String
    var voice = "", macVoice = "", job = "", greeting = ""
    var soundsLike: [String] = []

    init?(_ item: [String: Any]) {
        guard let name = item["name"] as? String, !name.isEmpty else { return nil }
        self.name = name
        voice = item["voice"] as? String ?? ""
        macVoice = item["macVoice"] as? String ?? ""
        job = item["job"] as? String ?? ""
        greeting = item["greeting"] as? String ?? ""
        soundsLike = item["soundsLike"] as? [String] ?? []
    }
}

/// Finds out which bird you called: "Rook, is this a good plan?" or "Hey Wren".
enum Roll {
    /// The bird named at the start, and whether you said nothing but the name.
    /// Short names are easy to mishear, so this also looks at the recognizer's other guesses and at
    /// each bird's soundsLike. Those need a greeting before them or a pause after them, so
    /// "Look at this" doesn't call Rook.
    static func call(_ words: String, or others: [String] = [], among birds: [Bird]) -> (bird: Bird, onlyName: Bool)? {
        for bird in birds {
            if let rest = afterName(bird.name, in: words, strict: false) { return (bird, rest.isEmpty) }
        }
        for bird in birds {
            for sound in bird.soundsLike {
                if let rest = afterName(sound, in: words, strict: true) { return (bird, rest.isEmpty) }
            }
        }
        for guess in others {
            for bird in birds where afterName(bird.name, in: guess, strict: true) != nil {
                return (bird, words.split(separator: " ").count <= 2 && afterName(bird.name, in: guess, strict: true) == "")
            }
        }
        return nil
    }

    private static func afterName(_ name: String, in words: String, strict: Bool) -> Substring? {
        let name = NSRegularExpression.escapedPattern(for: name) + #"\b(?!['’])"#
        let greeting = #"(hey|hi|hello|ok|okay)\b\W*(there\b\W*)?"#
        let pattern = strict ? #"^\W*(\#(greeting)\#(name)|\#(name)(?=\s*([,.!?]|$)))\W*"# : #"^\W*(\#(greeting))?\#(name)\W*"#
        return words.range(of: pattern, options: [.regularExpression, .caseInsensitive]).map { words[$0.upperBound...] }
    }
}
