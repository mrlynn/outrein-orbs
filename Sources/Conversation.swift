import Foundation

/// Runs one round of talking: listen, think, answer. The panel shows whatever `state` says.
@MainActor
final class Conversation {
    enum Mode: String { case idle, listening, thinking, answering }
    struct State { var mode = Mode.idle; var who = ""; var words = ""; var answer = ""; var note = "" }

    private(set) var state = State() { didSet { onChange(state) } }
    var onChange: (State) -> Void = { _ in }

    let listener = Listener()
    let outrein: Outrein
    let assistant: Assistant
    let speaker: Speaker
    /// Everyone in the panel, as listed in panel.html.
    var birds: [Bird] = []

    private var picked = ""          // the bird you clicked, unless you call another by name
    private(set) var ending: String?      // the last note, kept until the voice has finished

    init() {
        outrein = Outrein()
        assistant = Assistant(outrein)
        speaker = Speaker(NaturalVoice(outrein))
        listener.onChange = { [weak self] s in
            guard let self else { return }
            let called = Roll.call(s.words, or: s.otherHearings, among: self.birds)?.bird.name
            self.state = State(mode: s.listening ? .listening : .idle, who: called ?? self.picked, words: s.words, note: s.note)
        }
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
            case .failure(let problem): self.end(with: Assistant.explain(problem))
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
    }

    private func bird(_ name: String) -> Bird? { birds.first { $0.name == name } }

    /// Saying a name first sends the question to that bird. Saying only a name gets a hello.
    private func heard(_ words: String, or others: [String]) {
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

    /// The one button: Talk, then Done, then Stop while an answer is on its way.
    func buttonPressed(by name: String) {
        if state.mode == .idle { state.who = name; picked = name }
        switch state.mode {
        case .idle:
            listener.start()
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
        listener.stop(discard: true)
        speaker.hush()
    }
}
