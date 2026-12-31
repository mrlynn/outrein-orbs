import Foundation

/// Runs one round of talking: listen, think, answer. The panel shows whatever `state` says.
@MainActor
final class Conversation {
    enum Mode: String { case idle, listening, thinking, answering }
    struct State { var mode = Mode.idle; var who = ""; var words = ""; var answer = ""; var note = "" }

    private(set) var state = State() { didSet { onChange(state) } }
    var onChange: (State) -> Void = { _ in }
    /// Something is missing that the setup window can help with.
    var onSetupNeeded: () -> Void = {}

    let listener = Listener()
    let outrein: Outrein
    let assistant: Assistant
    let speaker: Speaker
    /// Everyone in the panel, as listed in panel.html.
    var birds: [Bird] = []

    /// Whether a bird listens again after it has answered, and answers when you pause.
    /// Remembered the next time Orbs opens.
    var isHandsFree = UserDefaults.standard.object(forKey: "handsFree") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(isHandsFree, forKey: "handsFree")
            if !isHandsFree { goQuiet() }
        }
    }
    private var goesOn = false               // listen again when this answer has been said
    private var next: Task<Void, Never>?     // the moment between the voice and the microphone
    private var before = State()             // what the panel showed when it began to listen again

    private var picked = ""          // the bird you clicked, unless you call another by name
    private var askedByTyping = false     // a typed turn leaves the microphone off afterwards
    private(set) var ending: String?      // the last note, kept until the voice has finished

    init() {
        outrein = Outrein()
        assistant = Assistant(outrein)
        speaker = Speaker(NaturalVoice(outrein))
        listener.onChange = { [weak self] s in
            guard let self else { return }
            // A discarded listen can still report a last word or two. Don't let that wipe a typed question.
            if !s.listening, self.state.mode == .thinking || self.state.mode == .answering { return }
            let called = Roll.call(s.words, or: s.otherHearings, among: self.birds)?.bird.name
            // The last answer stays on show until you say something.
            let old = s.words.isEmpty ? self.before : State()
            self.state = State(mode: s.listening ? .listening : .idle, who: called ?? self.picked,
                               words: s.words.isEmpty ? old.words : s.words, answer: old.answer, note: s.note)
        }
        listener.onSetupNeeded = { [weak self] in self?.onSetupNeeded() }
        listener.onHeard = { [weak self] words, others in self?.heard(words, or: others) }
        assistant.onText = { [weak self] text in
            self?.state.mode = .answering
            self?.state.answer = text
            self?.state.note = ""
            self?.speaker.follow(text, finished: false)
        }
        assistant.onEnd = { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let saved):
                self.speaker.follow(self.state.answer, finished: true)
                self.end(with: saved ? "Answered on this Mac. The chat is in Outrein." : "Answered on this Mac. The chat isn't saved.")
            case .failure(let problem):
                self.goesOn = false
                self.end(with: Assistant.explain(problem))
                if Assistant.needsSetup(problem) { self.onSetupNeeded() }
            }
        }
        speaker.onQuiet = { [weak self] in
            guard let self, let note = self.ending else { return }
            self.end(with: note)
        }
    }

    /// The turn is over once the answer is complete and the bird has finished saying it.
    private func end(with note: String) {
        if speaker.isTalking { ending = note; return }
        ending = nil
        state.mode = .idle
        state.note = note
        if goesOn, !speaker.isMuted, PanelInput.listenAgainAfterAnswer(handsFree: isHandsFree, askedByTyping: askedByTyping) {
            listenAgain()
        }
        goesOn = false
        askedByTyping = false
    }

    /// Waits a moment first, so the microphone doesn't catch the end of the bird's own voice.
    private func listenAgain() {
        next = Task {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled, state.mode == .idle else { return }
            before = state
            picked = state.who
            listener.start(handsFree: true, ifSilent: state.note)
        }
    }

    private func goQuiet() {
        goesOn = false
        next?.cancel()
    }

    /// "Thanks, Pip" and the like end a hands-free chat instead of asking something.
    static func isGoodbye(_ words: String, to birds: [Bird]) -> Bool {
        let names = birds.flatMap { [$0.name] + $0.soundsLike }.map { NSRegularExpression.escapedPattern(for: $0) + "|" }.joined()
        return words.range(of: #"^\W*((ok|okay|no|great)\W+)?((thanks|thank you)(\W+\w+)?|that['’]s (all|it)|stop( listening)?|never ?mind|good ?bye|bye)(\W+(\#(names)for now|very much|so much))?\W*$"#,
                    options: [.regularExpression, .caseInsensitive]) != nil
    }

    private func bird(_ name: String) -> Bird? { birds.first { $0.name == name } }

    /// Saying a name first sends the question to that bird. Saying only a name gets a hello.
    private func heard(_ words: String, or others: [String]) {
        if isHandsFree, Self.isGoodbye(words, to: birds) {
            state = State(who: picked, words: before.words, answer: before.answer, note: "OK. Press Talk when you need me.")
            return
        }
        goesOn = PanelInput.listenAgainAfterAnswer(handsFree: isHandsFree, askedByTyping: askedByTyping)
        guard let call = Roll.call(words, or: others, among: birds) else { ask(words); return }
        picked = call.bird.name
        state.who = picked
        guard call.onlyName else { ask(words); return }
        speaker.begin(voice: call.bird.voice, backup: call.bird.macVoice)
        state = State(mode: .answering, who: picked, words: words, answer: call.bird.greeting)
        speaker.follow(call.bird.greeting, finished: true)
        end(with: "Press Talk to answer.")
    }

    /// Choose who answers next. Not while someone is busy.
    func pick(_ name: String) {
        guard state.mode == .idle, name != state.who else { return }
        picked = name
        state = State(who: name)
    }

    /// Typing in the field while the microphone is on stops listening and drops what was heard.
    func typingStarted() {
        guard state.mode == .listening || listener.status.listening else { return }
        listener.stop(discard: true)
        goQuiet()
        if state.mode == .listening {
            state.mode = .idle
            state.note = ""
        }
    }

    /// A question typed in the panel. Empty text is ignored. Follow-ups stay in the same chat.
    func typed(_ raw: String) {
        guard let words = PanelInput.question(from: raw) else { return }
        guard PanelInput.canSendTyped(mode: state.mode.rawValue) else { return }
        if listener.status.listening { listener.stop(discard: true) }
        goQuiet()
        askedByTyping = true
        if state.who.isEmpty {
            let name = picked.isEmpty ? (birds.first?.name ?? "") : picked
            state.who = name
            picked = name
        }
        heard(words, or: [])
    }

    /// The one button: Talk, then Done, then Stop while an answer is on its way.
    func buttonPressed(by name: String) {
        askedByTyping = false
        if state.mode == .idle { state.who = name; picked = name }
        goQuiet()
        switch state.mode {
        case .idle:
            before = State()
            listener.start(handsFree: isHandsFree)
            assistant.warmUp(for: name, voice: !speaker.isMuted)
        case .listening: listener.stop()
        case .thinking, .answering:
            if ending != nil { speaker.stop(); return }     // the answer is complete, so only the voice stops
            assistant.cancel()
            speaker.stop()
            state.mode = .idle
            state.note = "Stopped."
        }
    }

    func ask(_ words: String) {
        speaker.begin(voice: bird(state.who)?.voice ?? "", backup: bird(state.who)?.macVoice ?? "")
        state = State(mode: .thinking, who: state.who, words: words, note: Assistant.wantsThinking(words) ? "Thinking it through on this Mac…" : "Thinking on this Mac…")
        assistant.ask(words, of: state.who, job: bird(state.who)?.job ?? "")
    }

    /// Hiding the panel turns the microphone off and forgets what was being said.
    /// An answer that is already on its way carries on silently, ready for when you look again.
    func panelHidden() {
        goQuiet()
        listener.stop(discard: true)
        speaker.hush()
        askedByTyping = false
    }
}
