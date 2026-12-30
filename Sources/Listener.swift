import Accelerate
import AVFoundation
import Speech
import os

/// Listens to the microphone and turns speech into words, on this Mac only.
/// SpeechTranscriber is Apple's on-device recognizer: it has no server mode.
@MainActor
final class Listener {
    /// What the panel should show right now.
    struct Status { var listening = false; var words = ""; var otherHearings: [String] = []; var note = "" }

    private(set) var status = Status() { didSet { onChange(status) } }
    var onChange: (Status) -> Void = { _ in }
    /// Called with everything you said, once you have finished.
    /// The list holds other ways the start may have sounded, such as "Rook," for "Look,".
    var onHeard: (String, [String]) -> Void = { _, _ in }

    /// The microphone or the speech files aren't ready, and the setup window can help.
    var onSetupNeeded: () -> Void = {}

    private var engine: AVAudioEngine?       // exists only while the microphone is on
    private var deviceWatcher: Any?
    private var transcription: Transcription?
    private var attempt = 0      // lets Stop cancel a start that is still getting ready
    private var ifSilent = ""

    /// `handsFree` means: finish by itself when you pause, or when you say nothing.
    /// `ifSilent` is what the panel says if there were no words.
    func start(handsFree: Bool = false, ifSilent: String = "I didn't hear any words. Press Talk to try again.") {
        attempt += 1
        self.ifSilent = ifSilent
        let mine = attempt
        status = Status(listening: true, words: "", note: "Getting ready…")
        Task { [self] in
            do {
                guard await AVCaptureDevice.requestAccess(for: .audio) else { throw Problem.noPermission }
                let new = try await Transcription { [weak self] words, others in
                    guard let self, self.attempt == mine else { return }
                    self.status = Status(listening: self.status.listening, words: words, otherHearings: others, note: self.status.note)
                }
                guard mine == attempt, status.listening else { await new.finish(); return }
                transcription = new
                try startMicrophone(into: new)
                status.note = "Listening. Your voice stays on this Mac."
                if handsFree { stopAfterPause(in: new, mine) }
            } catch {
                guard mine == attempt, status.listening else { return }
                stopMicrophone()
                transcription = nil
                status = Status(note: (error as? Problem)?.message ?? "Something went wrong: \(error.localizedDescription)")
                if case .noPermission? = error as? Problem { onSetupNeeded() }
                if case .notDownloaded? = error as? Problem { onSetupNeeded() }
            }
        }
    }

    /// Checks ten times a second whether you have finished.
    private func stopAfterPause(in transcription: Transcription, _ mine: Int) {
        Task { [weak self] in
            var pause = Pause(from: Date())
            while let self, self.attempt == mine, self.status.listening {
                if pause.isOver(words: self.status.words, lastSound: transcription.feeder.lastSound, now: Date()) { return self.stop() }
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
    }

    /// `discard` means: stop listening, and do nothing with the words.
    func stop(discard: Bool = false) {
        guard status.listening else { return }
        stopMicrophone()
        status.listening = false
        status.note = ""
        let old = transcription, mine = attempt
        transcription = nil
        Task { [self] in
            await old?.finish()      // the last word or two can arrive just after stopping
            guard mine == attempt else { return }
            attempt += 1
            if discard { return }
            // Silence is sometimes heard as a stray mark, such as an apostrophe.
            if !status.words.contains(where: { $0.isLetter || $0.isNumber }) {
                status = Status(note: ifSilent)
            } else {
                onHeard(status.words, status.otherHearings)
            }
        }
    }

    private func startMicrophone(into transcription: Transcription) throws {
        let engine = AVAudioEngine()
        self.engine = engine
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { throw Problem.noMicrophone }
        Self.tap(input, format, transcription.feeder)
        engine.prepare()
        try engine.start()
        // If the microphone is unplugged or swapped, stop instead of pretending to listen.
        deviceWatcher = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.stop(discard: true)
                self?.status.note = "The microphone changed. Press Talk to start again."
            }
        }
    }

    /// Audio arrives on a background thread, so this must not belong to the main one.
    nonisolated private static func tap(_ input: AVAudioInputNode, _ format: AVAudioFormat, _ feeder: AudioFeeder) {
        input.installTap(onBus: 0, bufferSize: 4096, format: format) { buffer, _ in feeder.add(buffer) }
    }

    private func stopMicrophone() {
        if let deviceWatcher { NotificationCenter.default.removeObserver(deviceWatcher) }
        deviceWatcher = nil
        engine?.inputNode.removeTap(onBus: 0)
        engine?.stop()
        engine = nil
    }

    enum Problem: Error {
        case noPermission, noMicrophone, notDownloaded, notOnThisMac
        var message: String {
            switch self {
            case .noPermission: "Outrein Orbs can't use the microphone yet. Turn it on in System Settings, Privacy & Security, Microphone."
            case .noMicrophone: "I can't find a microphone. Plug one in, then press Talk again."
            case .notDownloaded: "Your Mac needs Apple's speech files before I can listen. Download them in Set Up Orbs."
            case .notOnThisMac: "On-device speech isn't available for your language on this Mac, so I won't listen. Nothing was sent anywhere."
            }
        }
    }
}

/// Decides when you have finished speaking, from the sound and from the words.
/// The recognizer reports words about a second late, so the words alone can't tell.
struct Pause {
    private var lastWord: Date, letters = 0

    init(from start: Date) { lastWord = start }

    private func wordless(_ now: Date) -> Double { now.timeIntervalSince(lastWord) }

    mutating func isOver(words: String, lastSound: Date?, now: Date) -> Bool {
        // The recognizer also goes back to add commas and capitals. Only more letters mean more words.
        let count = words.count { $0.isLetter || $0.isNumber }
        if count > letters { letters = count; lastWord = now }
        guard let lastSound else { return wordless(now) > (letters == 0 ? 8 : 2.5) }      // too faint to go by loudness
        let quiet = now.timeIntervalSince(lastSound), wordless = wordless(now)
        if letters == 0 { return wordless > 8 && quiet > 1.5 || wordless > 15 }
        return quiet > 1.5 && wordless > 1.1 || wordless > 4      // a noisy room is never quiet
    }
}

/// Tells speech from the steady noise of the room, by how loud it is.
struct Loudness {
    private var recent: [Float] = []         // about five seconds

    mutating func isSpeech(_ level: Float) -> Bool {
        guard level > 0 else { return false }          // a microphone can start with pure silence
        recent.append(level)
        if recent.count > 50 { recent.removeFirst() }
        return level > max(recent.min()! * 3, 0.002)
    }
}

/// Apple's speech model for your language. macOS downloads it, keeps it, and shares it between apps.
enum SpeechFiles {
    /// Your language, if this Mac can recognize it by itself.
    static var locale: Locale? {
        get async {
            guard SpeechTranscriber.isAvailable else { return nil }
            return await SpeechTranscriber.supportedLocale(equivalentTo: .current)
        }
    }

    static func areHere(for locale: Locale) async -> Bool {
        await SpeechTranscriber.installedLocales.contains { $0.identifier(.bcp47) == locale.identifier(.bcp47) }
    }

    /// Asks macOS to fetch them from Apple. Only happens when you press the button in the setup window.
    static func download(for locale: Locale) async throws {
        let transcriber = SpeechTranscriber(locale: locale, preset: .progressiveTranscription)
        try await AssetInventory.assetInstallationRequest(supporting: [transcriber])?.downloadAndInstall()
    }
}

/// One stretch of listening: sound goes in, words come out.
@MainActor
final class Transcription {
    let feeder: AudioFeeder
    private let analyzer: SpeechAnalyzer
    private var reader: Task<Void, Never>?

    init(onWords: @escaping (String, [String]) -> Void) async throws {
        // Only go ahead if the speech model is already on this Mac.
        guard let locale = await SpeechFiles.locale else { throw Listener.Problem.notOnThisMac }
        guard await SpeechFiles.areHere(for: locale) else { throw Listener.Problem.notDownloaded }

        let transcriber = {
            let live = SpeechTranscriber.Preset.progressiveTranscription
            return SpeechTranscriber(locale: locale, transcriptionOptions: live.transcriptionOptions,
                                     reportingOptions: live.reportingOptions.union([.alternativeTranscriptions]),
                                     attributeOptions: live.attributeOptions)
        }()
        guard let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber])
        else { throw Listener.Problem.notOnThisMac }

        let (sound, soundIn) = AsyncStream.makeStream(of: AnalyzerInput.self)
        feeder = AudioFeeder(to: format, soundIn)
        analyzer = SpeechAnalyzer(modules: [transcriber])
        reader = Task {
            var settled = ""         // words the recognizer has made up its mind about
            var openings: [String] = []      // other guesses at how you began
            do {
                for try await result in transcriber.results {
                    let latest = String(result.text.characters)
                    if settled.isEmpty { openings = result.alternatives.map { String($0.characters) } }
                    if result.isFinal { settled += latest }
                    onWords((result.isFinal ? settled : settled + latest).trimmingCharacters(in: .whitespacesAndNewlines), openings)
                }
            } catch { NSLog("Orbs: listening ended early: \(error)") }
        }
        try await analyzer.start(inputSequence: sound)
    }

    func finish() async {
        feeder.end()
        guard feeder.gotSound else { await analyzer.cancelAndFinishNow(); return }
        // Finishing takes a moment. If it ever gets stuck, give up after three seconds.
        let giveUp = Task { [analyzer] in
            try await Task.sleep(for: .seconds(3))
            await analyzer.cancelAndFinishNow()
        }
        try? await analyzer.finalizeAndFinishThroughEndOfInput()
        await reader?.value
        giveUp.cancel()
    }
}

/// Converts microphone sound into the format the recognizer wants.
final class AudioFeeder: @unchecked Sendable {
    private let target: AVAudioFormat
    private let out: AsyncStream<AnalyzerInput>.Continuation
    private var converter: AVAudioConverter?
    private(set) var gotSound = false
    private var loudness = Loudness()
    private let heard = OSAllocatedUnfairLock<Date?>(initialState: nil)
    /// When something louder than the room was last heard.
    var lastSound: Date? { heard.withLock { $0 } }

    init(to target: AVAudioFormat, _ out: AsyncStream<AnalyzerInput>.Continuation) {
        self.target = target
        self.out = out
    }

    func add(_ buffer: AVAudioPCMBuffer) {
        if let samples = buffer.floatChannelData?[0] {
            var level: Float = 0
            vDSP_rmsqv(samples, buffer.stride, &level, vDSP_Length(buffer.frameLength))
            if loudness.isSpeech(level) { heard.withLock { $0 = Date() } }
        }
        if converter?.inputFormat != buffer.format {
            converter = AVAudioConverter(from: buffer.format, to: target)
            converter?.primeMethod = .none
        }
        let room = AVAudioFrameCount(Double(buffer.frameLength) * target.sampleRate / buffer.format.sampleRate) + 32
        guard let converter, let result = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: room) else { return }
        var used = false
        var error: NSError?
        converter.convert(to: result, error: &error) { _, state in
            if used { state.pointee = .noDataNow; return nil }
            used = true
            state.pointee = .haveData
            return buffer
        }
        if error == nil, result.frameLength > 0 {
            gotSound = true
            out.yield(AnalyzerInput(buffer: result))
        }
    }

    func end() { out.finish() }
}
