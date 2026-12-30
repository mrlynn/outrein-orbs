import AppKit
import AVFoundation
import SwiftUI

/// Finds out what is still missing, and gets it.
@MainActor
final class Setup: ObservableObject {
    enum Step: String { case answers, voice, speech, microphone }
    enum Status: Equatable {
        case checking, ready(String), missing(String, button: String)
        case working(String, done: Double?)
    }

    @Published private(set) var status: [Step: Status] = [:]
    /// The voice only needs a line of its own when Outrein answers but has no natural voice yet.
    @Published private(set) var steps: [Step] = [.answers, .speech, .microphone]
    private let outrein: Outrein
    private let fetch = Fetch()
    private var isBusy = false

    init(_ outrein: Outrein) { self.outrein = outrein }

    var isReady: Bool {
        steps.allSatisfy { step in
            if step == .voice { return true }        // the Mac's own voices stand in
            if case .ready = status[step] { return true }
            return false
        }
    }
    private func isWorking(_ step: Step) -> Bool { if case .working = status[step] { true } else { false } }

    func check() async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }

        status[.microphone] = switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized: .ready("Only on after you press Talk, and while you chat.")
        case .notDetermined: .missing("Your Mac will ask you. It's only on after you press Talk, and while you chat.", button: "Allow…")
        default: .missing("Switch Outrein Orbs on under Privacy & Security, Microphone.", button: "Open Settings")
        }

        if !isWorking(.speech) {
            if let locale = await SpeechFiles.locale {
                status[.speech] = await SpeechFiles.areHere(for: locale) ? .ready("Your voice is turned into words on this Mac.")
                    : .missing("Your Mac gets Apple's speech files. After that, your voice never leaves this Mac.", button: "Download")
            } else {
                status[.speech] = .missing("This Mac can't recognize speech in your language by itself, so Orbs can't listen.", button: "")
            }
        }

        if !isWorking(.answers) { await checkAnswers() }
    }

    private func checkAnswers() async {
        do {
            try await outrein.open()
            guard !outrein.isOwnEngine else {
                steps = [.answers, .speech, .microphone]
                status[.answers] = .ready("\(Engine.suggestion().label) and the birds' voices are on this Mac.")
                return
            }
            let hasVoices = try await (outrein.list()["voices"] as? [Any])?.isEmpty == false
            status[.answers] = .ready("Using your Outrein, and the model you use there.")
            steps = hasVoices ? [.answers, .speech, .microphone] : [.answers, .voice, .speech, .microphone]
            status[.voice] = .missing("In Outrein, open Settings, then General, and press Get it beside Pip's natural voice. Until then the birds use your Mac's voices.", button: "Open Outrein")
        } catch {
            steps = [.answers, .speech, .microphone]
            status[.answers] = offer(error)
        }
    }

    /// Suggests one model, the one that suits this Mac.
    private func offer(_ problem: Error) -> Status {
        guard Engine.program != nil else {
            return .missing("This copy of Outrein Orbs was built without its own engine, so it needs the free Outrein app and a model in it.", button: "Get Outrein")
        }
        guard !Engine.isReady else { return .missing(Assistant.explain(problem), button: "Try Again") }
        let model = Engine.suggestion(), size = Engine.missing(for: model).reduce(0) { $0 + $1.bytes }
        guard Engine.freeDisk > size + Engine.spare else {
            return .missing("The model for this Mac needs \(Self.gigabytes(size + Engine.spare)) of free disk space. Make some room, then come back.", button: "")
        }
        let memory = ProcessInfo.processInfo.physicalMemory >> 30
        return .missing("\(model.label) suits this Mac's \(memory) GB of memory. With the birds' voices, it's a \(Self.gigabytes(size)) download from Hugging Face. After that it works without the internet.", button: "Download")
    }

    static func gigabytes(_ bytes: Int64) -> String { String(format: "%.1f GB", Double(bytes) / 1e9) }

    func help(with step: Step) {
        switch step {
        case .answers where Engine.program == nil:
            NSWorkspace.shared.open(URL(string: "https://github.com/mrlynn/outrein/releases/latest")!)
        case .answers: getModel()
        case .voice:
            guard let app = Outrein.program()?.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent() else { return }
            NSWorkspace.shared.openApplication(at: app, configuration: .init())
        case .speech:
            status[.speech] = .working("Your Mac is downloading them from Apple…", done: nil)
            Task {
                do {
                    if let locale = await SpeechFiles.locale { try await SpeechFiles.download(for: locale) }
                    status[.speech] = .checking
                    await check()
                } catch {
                    status[.speech] = .missing("The download didn't finish. \(error.localizedDescription)", button: "Try Again")
                }
            }
        case .microphone:
            if AVCaptureDevice.authorizationStatus(for: .audio) == .notDetermined {
                Task { _ = await AVCaptureDevice.requestAccess(for: .audio); await check() }
            } else {
                NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone")!)
            }
        }
    }

    private func getModel() {
        guard !isFetching else { return }
        let files = Engine.missing(for: Engine.suggestion())
        status[.answers] = .working("Starting the download…", done: 0)
        fetch.onProgress = { [weak self] now, all in
            guard let self, self.isWorking(.answers) else { return }
            self.status[.answers] = .working(now >= all ? "Almost there…" : "\(Self.gigabytes(now)) of \(Self.gigabytes(all)). You can close this window.",
                                             done: Double(now) / Double(max(all, 1)))
        }
        Task {
            do {
                try await fetch.get(files)
                status[.answers] = .checking
                await checkAnswers()
                rememberIfReady()
            } catch let error as URLError where error.code == .cancelled {
                status[.answers] = .missing("Paused. It goes on from where it stopped.", button: "Continue")
            } catch {
                status[.answers] = .missing("The download stopped. \(error.localizedDescription)", button: "Continue")
            }
        }
    }

    func pause(then done: @escaping () -> Void = {}) { fetch.pause(then: done) }
    var isFetching: Bool { isWorking(.answers) }

    func rememberIfReady() { if isReady { UserDefaults.standard.set(true, forKey: "isSetUp") } }
}

/// The window that opens by itself the first time, and later from the menu.
@MainActor
final class SetupWindow: NSObject, NSWindowDelegate {
    let setup: Setup
    private(set) var window: NSWindow?
    private var checks: Task<Void, Never>?

    init(_ outrein: Outrein) {
        setup = Setup(outrein)
        Art.titleFont
    }

    /// Once everything has been there, Orbs doesn't look again unless something goes wrong.
    func showIfNeeded() {
        guard !UserDefaults.standard.bool(forKey: "isSetUp") else { return }
        Task {
            await setup.check()
            if setup.isReady { setup.rememberIfReady() } else { show() }
        }
    }

    func show() {
        if window == nil {
            let new = NSWindow(contentViewController: NSHostingController(rootView: SetupView(setup: setup) { [weak self] in self?.window?.close() }))
            new.title = "Set Up Outrein Orbs"
            new.styleMask = [.titled, .closable]
            new.isReleasedWhenClosed = false
            new.delegate = self
            new.center()
            window = new
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
        // Keep looking while it is open, so each tick appears when you come back from Outrein.
        checks?.cancel()
        checks = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                await self.setup.check()
                self.setup.rememberIfReady()
                try? await Task.sleep(for: .seconds(3))
            }
        }
    }

    func windowWillClose(_ notification: Notification) { checks?.cancel() }
}

struct SetupView: View {
    @ObservedObject var setup: Setup
    let close: () -> Void

    private let names: [Setup.Step: String] = [
        .answers: "Answers and voices", .voice: "Natural voices (optional)", .speech: "Speech recognition", .microphone: "Microphone",
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 14) {
                if let pip = Art.image("orb.png") {
                    Image(nsImage: pip).resizable().scaledToFill().frame(width: 52, height: 52).clipShape(Circle()).accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(setup.isReady ? "Outrein Orbs is ready" : "Welcome to Outrein Orbs").font(.custom("Source Serif 4", size: 23).weight(.medium))
                    Text(setup.isReady ? "Click the orb in the corner of your screen, press Talk, and ask something."
                                       : "It works by itself, and with Outrein if you have it. Everything runs on this Mac.")
                        .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
            VStack(spacing: 0) {
                ForEach(setup.steps, id: \.self) { step in
                    if step != setup.steps.first { Divider() }
                    row(step).padding(.vertical, 11)
                }
            }
            HStack {
                Spacer()
                Button(setup.isReady ? "Done" : "Later", action: close).keyboardShortcut(.cancelAction)
            }
        }
        .padding(24)
        .frame(width: 480)
        .background(Color.paper)
        .tint(.evergreen)
    }

    @ViewBuilder private func row(_ step: Setup.Step) -> some View {
        let status = setup.status[step] ?? .checking
        let isDone = if case .ready = status { true } else { false }
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(isDone ? AnyShapeStyle(Color.evergreen) : AnyShapeStyle(.tertiary))
                .accessibilityLabel(isDone ? "Done" : "Not done")
            VStack(alignment: .leading, spacing: 3) {
                Text(names[step] ?? "").fontWeight(.medium)
                switch status {
                case .checking: note("Checking…")
                case .ready(let text), .missing(let text, _): note(text)
                case .working(let text, let done):
                    if let done { ProgressView(value: done) } else { ProgressView().progressViewStyle(.linear) }
                    note(text).monospacedDigit()
                }
            }
            Spacer(minLength: 8)
            if case .missing(_, let button) = status, !button.isEmpty { Button(button) { setup.help(with: step) }.buttonStyle(.borderedProminent) }
            if case .working = status, step == .answers { Button("Pause") { setup.pause() } }
        }
    }

    private func note(_ text: String) -> some View {
        Text(text).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }
}

/// The colors from panel.html, for light mode and dark mode.
extension Color {
    static let paper = pair(0xf4f9f9, 0x0f1817)
    static let evergreen = pair(0x047a62, 0x2f8f74)

    private static func pair(_ light: Int, _ dark: Int) -> Color {
        Color(nsColor: NSColor(name: nil) { look in
            let hex = look.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
        })
    }
}
