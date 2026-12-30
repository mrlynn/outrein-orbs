import AppKit

/// The connection to what answers the questions and makes the voice: your Outrein if it is ready,
/// or else the copy of Outrein's engine inside Orbs, with a model of its own.
/// Orbs starts `outrein companion` and keeps it open. They swap one JSON message per line, so nothing
/// goes over a network. When Orbs quits or crashes, the line closes and the other side stops by itself.
/// The messages are described in Outrein's docs/companion.md.
@MainActor
final class Outrein {
    typealias Message = [String: Any]

    enum Problem: Error {
        case notSetUp, closed(String)
        case said(code: String, message: String)       // Outrein's own answer
    }

    /// The version of the messages that Orbs speaks.
    private static let version = 1
    /// Ending the connection after ten quiet minutes frees the memory it uses.
    static var patience: Double = 600

    /// Where answers come from now. Known once the connection is open.
    private(set) var isOwnEngine = false

    /// Outrein's program, wherever the app is kept. For testing, ORBS_OUTREIN can name another one.
    static var program: () -> URL? = {
        if let chosen { return chosen }
        return best(of: NSWorkspace.shared.urlsForApplications(withBundleIdentifier: "com.outrein.app"))
            .flatMap(Bundle.init(url:))?.executableURL
    }
    private static let chosen = ProcessInfo.processInfo.environment["ORBS_OUTREIN"].map(URL.init(fileURLWithPath:))

    /// Outrein sets up its folder, and welcomes you, the first time it opens. Orbs must not get there first.
    private static var hasBeenOpened: Bool {
        FileManager.default.fileExists(atPath: URL.applicationSupportDirectory.appendingPathComponent("com.outrein.app/outrein.db").path)
    }

    /// A Mac can hold several copies of Outrein, and macOS may name an old one first.
    /// Takes the newest, and between equals the one in an Applications folder (not, say, an open disk image).
    static func best(of copies: [URL]) -> URL? {
        func version(_ app: URL) -> String {
            // Read from the file, because Bundle remembers what it saw before an update.
            let info = NSDictionary(contentsOf: app.appendingPathComponent("Contents/Info.plist"))
            return info?["CFBundleShortVersionString"] as? String ?? "0"
        }
        func isInstalled(_ app: URL) -> Bool { app.deletingLastPathComponent().lastPathComponent == "Applications" }
        return copies.max { a, b in
            switch version(a).compare(version(b), options: .numeric) {
            case .orderedAscending: true
            case .orderedDescending: false
            case .orderedSame: !isInstalled(a) && isInstalled(b)
            }
        }
    }

    private var line: Line?
    private var opening: Task<Void, Error>?
    private var isConnected = false
    private var waiting: [Int: AsyncThrowingStream<Message, Error>.Continuation] = [:]
    private var lastID = 0
    private var idle: Task<Void, Never>?

    /// Starts Outrein's side if needed. Everyone who asks meanwhile waits for the same start.
    func open() async throws {
        if opening == nil {
            opening = Task {
                do { try await start(); isConnected = true } catch { close(); throw error }
            }
        }
        try await opening?.value
    }

    /// Sends a request. The stream gives the messages on the way and then the last one, or throws a Problem.
    /// Cancelling the task that reads the stream stops the request.
    func send(_ type: String, _ fields: Message = [:], within seconds: Double? = nil) -> (id: Int, news: AsyncThrowingStream<Message, Error>) {
        lastID += 1
        let id = lastID
        let (news, hand) = AsyncThrowingStream<Message, Error>.makeStream()
        waiting[id] = hand
        hand.onTermination = { [weak self] end in
            if case .cancelled = end { Task { @MainActor in self?.waiting[id] = nil; self?.stop(id); self?.rest() } }
        }
        write(fields.merging(["id": id, "type": type]) { $1 })
        idle?.cancel()
        if let seconds {
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(seconds))
                guard let self, self.waiting[id] != nil else { return }
                self.stop(id)
                self.finish(id, Problem.closed("It took too long."))
            }
        }
        return (id, news)
    }

    /// Ends a request early. Its last message still comes.
    func stop(_ id: Int) {
        lastID += 1
        write(["id": lastID, "type": "stop", "of": id])
    }

    func close(_ why: String = "The engine stopped.") {
        opening = nil
        isConnected = false
        idle?.cancel()
        leave(why)
    }

    private func start() async throws {
        var trouble: Error = Problem.notSetUp
        // An Outrein without the command would open its window instead, so look before starting it.
        if let program = Self.program(), await Self.knowsCompanion(program), Self.chosen != nil || Self.hasBeenOpened {
            do {
                try await connect(to: program, ["companion"])
                isOwnEngine = false
                if Self.chosen != nil { return }
                if try await list()["model"] is String { return }
            } catch { trouble = error }
            leave()
        }
        guard let engine = Engine.program, Engine.isReady else { throw trouble }
        try await connect(to: engine, ["--data-dir", Engine.folder.path, "companion"], standalone: true)
        isOwnEngine = true
    }

    private func connect(to program: URL, _ arguments: [String], standalone: Bool = false) async throws {
        let new = Line()
        new.onMessage = { [weak self, weak new] in if let self, self.line === new { self.received($0) } }
        new.onEnd = { [weak self, weak new] in
            guard let self, self.line === new else { return }
            // While a connection is being made there may be another one to try, so only this one ends.
            if self.isConnected { self.close($0) } else { self.leave($0) }
        }
        do { try new.open(program, arguments) } catch { throw Problem.closed("The engine didn't start.") }
        line = new
        // "standalone" tells the engine that there may be no Outrein to send anyone to.
        for try await _ in send("hello", ["version": Self.version, "standalone": standalone], within: 20).news {}
    }

    /// Lets go of this connection to try another.
    private func leave(_ why: String = "The engine stopped.") {
        let old = line
        line = nil
        old?.close()
        for id in waiting.keys { finish(id, Problem.closed(why)) }
    }

    /// The model that answers, and the voices.
    func list() async throws -> Message {
        var last: Message = [:]
        for try await news in send("list", within: 30).news { last = news }
        return last
    }

    private static func knowsCompanion(_ program: URL) async -> Bool {
        await Task.detached {
            let run = Process(), output = Pipe()
            run.executableURL = program
            run.arguments = ["--help"]
            run.standardInput = FileHandle.nullDevice
            run.standardOutput = output
            run.standardError = FileHandle.nullDevice
            guard (try? run.run()) != nil else { return false }
            let help = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            return help.range(of: #"(?m)^\s+companion\s"#, options: .regularExpression) != nil
        }.value
    }

    private func write(_ message: Message) { line?.write(message) }

    private func received(_ message: Message) {
        guard let id = message["id"] as? Int, let hand = waiting[id] else { return }     // such as the answer to a stop
        switch message["type"] as? String {
        case "problem":
            finish(id, Problem.said(code: message["code"] as? String ?? "failed", message: message["message"] as? String ?? ""))
        case "hello", "ready", "done":
            hand.yield(message)
            finish(id, nil)
        default: hand.yield(message)
        }
    }

    private func finish(_ id: Int, _ problem: Problem?) {
        waiting.removeValue(forKey: id)?.finish(throwing: problem)
        rest()
    }

    private func rest() {
        idle?.cancel()
        guard waiting.isEmpty, line != nil else { return }
        idle = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Self.patience))
            if !Task.isCancelled { self?.close() }
        }
    }
}

/// The running command, and the reading and writing of its lines.
private final class Line: @unchecked Sendable {
    /// Both are called on the main thread, in order.
    var onMessage: @MainActor (Outrein.Message) -> Void = { _ in }
    var onEnd: @MainActor (String) -> Void = { _ in }

    private let run = Process(), to = Pipe(), from = Pipe()
    private var unread = Data(), lastWords = "The engine stopped."

    func open(_ program: URL, _ arguments: [String]) throws {
        run.executableURL = program
        run.arguments = arguments
        run.standardInput = to
        run.standardOutput = from
        run.standardError = FileHandle.nullDevice
        from.fileHandleForReading.readabilityHandler = { [weak self] in self?.read($0) }
        try run.run()
    }

    func write(_ message: Outrein.Message) {
        guard var data = try? JSONSerialization.data(withJSONObject: message) else { return }
        data.append(10)
        try? to.fileHandleForWriting.write(contentsOf: data)
    }

    /// Outrein's side stops, along with the models it loaded, as soon as this closes.
    func close() {
        try? to.fileHandleForWriting.close()
    }

    private func read(_ handle: FileHandle) {
        let new = handle.availableData
        if new.isEmpty {
            handle.readabilityHandler = nil
            let why = lastWords
            DispatchQueue.main.async { MainActor.assumeIsolated { self.onEnd(why) } }
            return
        }
        unread.append(new)
        while let end = unread.firstIndex(of: 10) {
            let item = try? JSONSerialization.jsonObject(with: unread[unread.startIndex..<end]) as? Outrein.Message
            unread = Data(unread[unread.index(after: end)...])
            guard let item else { continue }
            // A command that can't run says why, without an id.
            if item["id"] == nil { if let why = item["error"] as? String { lastWords = why }; continue }
            DispatchQueue.main.async { MainActor.assumeIsolated { self.onMessage(item) } }
        }
    }
}
