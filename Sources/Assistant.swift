import Foundation

/// Answers questions with a chat model from Outrein, and streams back the reply.
/// The model is a file on this Mac, and stays loaded between questions so answers start quickly.
@MainActor
final class Assistant {
    var onText: (String) -> Void = { _ in }          // the reply so far
    var onEnd: (Problem?) -> Void = { _ in }         // nil means it went well

    enum Problem: Error {
        case notInstalled, noLocalModel, slowStart, failed(String)
        var message: String {
            switch self {
            case .notInstalled: "I couldn't find Outrein in your Applications folder, so I can't answer yet."
            case .noLocalModel: "Outrein has no built-in model on this Mac that I can use. Add one in Outrein, under Settings, Models. I won't use a cloud model."
            case .slowStart: "The model didn't load. Try asking again."
            case .failed(let why): "I couldn't answer: \(why)"
            }
        }
    }

    private typealias Message = [String: String]
    private struct Chat { var messages: [Message]; var lastUsed: Date }

    static var folder = URL.applicationSupportDirectory.appending(path: "com.outrein.app/llm/models")
    private var chats: [String: Chat] = [:]          // one for each bird
    private var current: Task<Void, Never>?
    private var turn = 0

    private let server = LocalServer(options: {
        localModel().map { ["--model", $0.path, "--ctx-size", "16384", "--jinja"] }
    }, firstWord: { server in
        let hello = server.request("/v1/chat/completions", body([["role": "user", "content": "Hi"]], thinking: false, longest: 1))
        return ((try? await server.web.data(for: hello))?.1 as? HTTPURLResponse)?.statusCode == 200
    })

    /// Called when you press Talk, so the model is loaded by the time you finish speaking.
    func warmUp() { server.warmUp() }

    func ask(_ question: String, of name: String, job: String) {
        cancel()
        let mine = turn
        current = Task {
            var problem: Problem?
            do { try await answer(question, of: name, job: job, turn: mine) }
            catch { problem = error as? Problem ?? .failed(error.localizedDescription) }
            guard mine == turn else { return }       // cancelled, or replaced by a newer question
            onEnd(problem)
        }
    }

    /// Stops the current answer, if there is one. The model stays loaded.
    func cancel() {
        turn += 1
        current?.cancel()
        current = nil
    }

    func quit() {
        cancel()
        server.quit()
    }

    private func answer(_ question: String, of name: String, job: String, turn mine: Int) async throws {
        guard LocalServer.isInstalled else { throw Problem.notInstalled }
        guard Self.localModel() != nil else { throw Problem.noLocalModel }

        // Keep the same chat going, but start a new one after ten quiet minutes.
        var chat: Chat
        if let old = chats[name], old.lastUsed.timeIntervalSinceNow > -600 { chat = old } else {
            chat = Chat(messages: [["role": "system", "content": await Self.instructions(for: name, job: job)]], lastUsed: Date())
        }
        // Let go of the oldest questions in a long chat, but never of the instructions.
        while chat.messages.count > 21 { chat.messages.removeSubrange(1...2) }
        chat.messages.append(["role": "user", "content": question])

        guard await server.ready(within: 60) else {
            if Task.isCancelled { return }
            throw Problem.slowStart
        }
        let thinking = Self.wantsThinking(question)
        let request = server.request("/v1/chat/completions", Self.body(chat.messages, thinking: thinking, longest: thinking ? 4000 : 800))
        var text = "", finished = false
        do {
            let (reply, status) = try await server.web.bytes(for: request)
            guard (status as? HTTPURLResponse)?.statusCode == 200 else { throw Problem.failed("the model refused the question. Try asking again.") }
            for try await line in reply.lines {
                guard mine == turn else { return }
                if line == "data: [DONE]" { finished = true; break }
                guard line.hasPrefix("data: "),
                      let item = try? JSONSerialization.jsonObject(with: Data(line.dropFirst(6).utf8)) as? [String: Any],
                      let delta = (item["choices"] as? [[String: Any]])?.first?["delta"] as? [String: Any],
                      let piece = delta["content"] as? String, !piece.isEmpty else { continue }
                text += piece
                onText(Self.plain(text))
            }
        } catch {
            if mine == turn { server.quit() }        // start afresh next time
            throw error
        }
        guard mine == turn else { return }
        guard finished else { throw Problem.failed("it stopped early. Try asking again.") }
        guard !Self.plain(text).isEmpty else { throw Problem.failed("the reply was empty. Try asking again.") }
        chat.messages.append(["role": "assistant", "content": text])
        chat.lastUsed = Date()
        chats[name] = chat
    }

    private static func body(_ messages: [Message], thinking: Bool, longest: Int) -> [String: Any] {
        var body: [String: Any] = ["messages": messages, "stream": longest > 1, "max_tokens": longest, "cache_prompt": true,
                                   "chat_template_kwargs": ["enable_thinking": thinking]]
        if thinking { body["thinking_budget_tokens"] = 700 }     // at most about half a minute
        return body
    }

    /// Answers come straight away unless you ask for more thought: "Think hard about this."
    static func wantsThinking(_ question: String) -> Bool {
        question.range(of: #"\bthink (really |very )?(hard|harder|carefully|deeply|it through|this through)\b"#,
                       options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// The largest chat model among Outrein's own that fits comfortably in memory.
    static func localModel() -> URL? {
        let roomy = Int(Double(ProcessInfo.processInfo.physicalMemory) * 0.4)
        let files = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: [.fileSizeKey], options: .skipsHiddenFiles)
        return (files?.allObjects as? [URL] ?? []).compactMap { file -> (URL, Int)? in
            let name = file.lastPathComponent
            guard file.pathExtension == "gguf",
                  name.range(of: #"mmproj|embed|bge-|rerank|whisper|kokoro|tts|-of-\d{5}"#, options: [.regularExpression, .caseInsensitive]) == nil,
                  let size = try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > 0, size < roomy else { return nil }
            return (file, size)
        }.max { $0.1 < $1.1 }?.0
    }

    /// Who the bird is: its job in panel.html, and the instructions of the Outrein assistant with its name.
    private static func instructions(for name: String, job: String) async -> String {
        var all = name.isEmpty ? "" : "You are \(name). "
        if !job.isEmpty { all += "Your job: \(job) " }
        if let own = await outreinInstructions(named: name), !own.isEmpty { all += "\n\n\(own)\n\n" }
        return all + "You can't look anything up, open files or use other apps here, so answer straight from what you know and don't point to sources. "
            + "We are talking out loud, and your reply is read aloud. Start with a sentence of fewer than ten words. Reply in a few short sentences of plain text, with no lists or symbols."
    }

    private static func outreinInstructions(named name: String) async -> String? {
        let run = Process(), output = Pipe()
        run.executableURL = URL(fileURLWithPath: "/Applications/Outrein.app/Contents/MacOS/outrein")
        run.arguments = ["list", "profiles"]
        run.standardOutput = output
        run.standardError = FileHandle.nullDevice
        guard (try? run.run()) != nil else { return nil }
        var data = Data()
        do { for try await byte in output.fileHandleForReading.bytes { data.append(byte) } } catch { return nil }
        let list = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["result"] as? [[String: Any]]
        return list?.first { ($0["name"] as? String)?.caseInsensitiveCompare(name) == .orderedSame }?["systemPrompt"] as? String
    }

    /// The panel shows plain text, so drop the stars some models use for bold.
    private static func plain(_ s: String) -> String {
        s.replacingOccurrences(of: "**", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
