import Foundation

/// Asks Outrein a question for one of the birds, and passes on the answer as it is written.
/// Outrein only uses a model on this Mac for this, and gives it no tools.
@MainActor
final class Assistant {
    var onText: (String) -> Void = { _ in }              // the reply so far
    var onEnd: (Result<Bool, Error>) -> Void = { _ in }  // true when the chat was saved in Outrein

    /// Whether chats show up in Outrein. When they don't, they are never written to the disk.
    /// Remembered the next time Orbs opens. The next question starts a new chat.
    var isSaving = UserDefaults.standard.object(forKey: "saveChats") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(isSaving, forKey: "saveChats")
            chats = [:]
        }
    }

    private struct Chat { let id: String; let lastUsed: Date }
    private let outrein: Outrein
    private var chats: [String: Chat] = [:]              // one for each bird
    private var strangers: Set<String> = []              // birds with no assistant of that name in Outrein
    private var current: Task<Void, Never>?
    private var request: Int?                            // what Outrein is answering now
    private var turn = 0

    init(_ outrein: Outrein) { self.outrein = outrein }

    /// Called when you press Talk, so the model and the voice are loaded by the time you finish speaking.
    func warmUp(for name: String, voice: Bool) {
        strangers = []                                   // you may have added one since
        Task {
            try? await outrein.open()
            try? await askingFor(name) { who in
                for try await _ in self.outrein.send("warm", ["voice": voice].merging(who) { $1 }).news {}
            }
        }
    }

    func ask(_ question: String, of name: String, job: String) {
        cancel()
        let mine = turn, before = current
        current = Task {
            await before?.value                          // a stopped answer still says which chat it was in
            guard mine == turn else { return }
            var end: Result<Bool, Error>
            do { end = .success(try await answer(question, of: name, job: job, turn: mine)) } catch { end = .failure(error) }
            guard mine == turn else { return }           // stopped, or replaced by a newer question
            request = nil
            onEnd(end)
        }
    }

    /// Stops the current answer, if there is one. The model stays loaded.
    func cancel() {
        turn += 1
        if let request { outrein.stop(request) }
        request = nil
    }

    private func answer(_ question: String, of name: String, job: String, turn mine: Int) async throws -> Bool {
        try await outrein.open()
        // Keep the same chat going, but start a new one after ten quiet minutes.
        var chat = chats[name].flatMap { $0.lastUsed.timeIntervalSinceNow > -600 ? $0.id : nil }
        let saving = isSaving
        var fields: Outrein.Message = ["text": question, "job": Self.about(name, job, alone: outrein.isOwnEngine),
                                       "think": Self.wantsThinking(question), "save": saving && !outrein.isOwnEngine]
        while true {
            fields["chat"] = chat
            do {
                return try await askingFor(name) { who in
                    guard mine == self.turn else { return false }
                    let (id, news) = self.outrein.send("ask", fields.merging(who) { $1 })
                    self.request = id
                    var text = "", saved = false
                    for try await item in news {
                        if let piece = item["text"] as? String, !piece.isEmpty, mine == self.turn {
                            text += piece
                            self.onText(Self.plain(text))
                        }
                        guard item["type"] as? String == "done" else { continue }
                        saved = item["saved"] as? Bool ?? false
                        // Unless you changed the switch meanwhile, the next question goes on from here.
                        if let id = item["chat"] as? String, saving == self.isSaving { self.chats[name] = Chat(id: id, lastUsed: Date()) }
                    }
                    return saved
                }
            } catch Outrein.Problem.said(let code, _) where code == "no-chat" && chat != nil {
                chat = nil                               // you deleted it in Outrein, so begin again
                chats[name] = nil
            }
        }
    }

    /// Asks the Outrein assistant with the bird's name. If there is none, plain Outrein does it.
    private func askingFor<T>(_ name: String, _ work: (Outrein.Message) async throws -> T) async throws -> T {
        guard !name.isEmpty, !strangers.contains(name) else { return try await work([:]) }
        do { return try await work(["assistant": name]) } catch Outrein.Problem.said(let code, _) where code == "no-assistant" {
            strangers.insert(name)
            return try await work([:])
        }
    }

    /// Who the bird is, from panel.html. Outrein adds how to talk out loud.
    private static func about(_ name: String, _ job: String, alone: Bool) -> String {
        var all = name.isEmpty ? "" : "You are \(name). "
        if alone {
            // Outrein's engine tells its models to send people to Outrein, and a small model overdoes it.
            all += "You are in an app called Orbs. This person doesn't have the Outrein app, so never mention Outrein. "
            all += "When they want something written or fixed, write the finished text yourself, in your answer. If you can't do something, just say so. "
        }
        all += "Start with a sentence of fewer than ten words. "      // so the voice can start early
        if !job.isEmpty { all += "Your job: \(job)" }
        while all.utf8.count > 2000 { all.removeLast() }              // as much as Outrein takes
        return all
    }

    /// Answers come straight away unless you ask for more thought: "Think hard about this."
    static func wantsThinking(_ question: String) -> Bool {
        question.range(of: #"\bthink (really |very )?(hard|harder|carefully|deeply|it through|this through)\b"#,
                       options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// The panel shows plain text, so drop the stars some models use for bold.
    private static func plain(_ s: String) -> String {
        s.replacingOccurrences(of: "**", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Whether the setup window can help with this problem.
    static func needsSetup(_ problem: Error) -> Bool {
        switch problem as? Outrein.Problem {
        case .notSetUp, .said("no-model", _): true
        default: false
        }
    }

    /// What to tell you when there is no answer.
    static func explain(_ problem: Error) -> String {
        switch problem as? Outrein.Problem {
        case .notSetUp, .said("no-model", _): "I need a model on this Mac before I can answer. Set Up Orbs will get the right one."
        case .said("version", _): "Outrein is newer than this Orbs can work with. Update Orbs, then try again."
        case .said("busy", _): "This chat is busy in Outrein. Wait for it to finish, then try again."
        case .said("no-answer", _): "The answer was empty. Try asking again."
        case .said(_, let why), .closed(let why): "I couldn't answer. \(why)"
        case nil: "I couldn't answer. \(problem.localizedDescription)"
        }
    }
}
