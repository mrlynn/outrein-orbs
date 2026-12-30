import Foundation

/// A lifelike voice: Kokoro, a small open model that runs on this Mac. Outrein downloads it.
@MainActor
final class NaturalVoice {
    /// The names used in panel.html, and what Kokoro calls them.
    static let names = ["heart": "af_heart", "bella": "af_bella", "michael": "am_michael", "fenrir": "am_fenrir",
                        "puck": "am_puck", "emma": "bf_emma", "george": "bm_george", "fable": "bm_fable"]
    static var folder = URL.applicationSupportDirectory.appending(path: "com.outrein.app/voice/models/Kokoro-82M")

    private var restUntil = Date.distantPast     // after a failure, use the Mac's voice for a while
    private let server = LocalServer(options: {
        let files = ["Kokoro-82M-F32.gguf", "mmproj-Kokoro-82M-F16.gguf"].map { folder.appending(path: $0).path }
        guard files.allSatisfy(FileManager.default.fileExists) else { return nil }
        // On the main processor, so it doesn't have to share the graphics chip with the chat model.
        return ["--model", files[0], "--mmproj", files[1], "--device", "none", "-ngl", "0", "--no-mmproj-offload",
                // Half the processor, and no waiting in a loop, so it copes when the Mac is busy.
                "--threads", "6", "--threads-batch", "6", "--poll", "0"]
    }, firstWord: { await ask("Hello.", "af_heart", $0) != nil })

    /// Loads the voice ahead of time, so the first sentence isn't late.
    func warmUp() { server.warmUp() }

    /// The sound of one sentence, or nil if the Mac's own voice should say it.
    /// Waits up to eight seconds for the voice to load.
    func sound(of text: String, in voice: String) async -> Data? {
        guard Date() > restUntil, await server.ready(within: 8) else { return nil }
        if let sound = await Self.ask(text, voice, server) { return sound }
        if !Task.isCancelled { quit(); restUntil = Date().addingTimeInterval(60) }
        return nil
    }

    func quit() { server.quit() }

    private static func ask(_ text: String, _ voice: String, _ server: LocalServer) async -> Data? {
        var request = server.request("/tts", ["input": text, "voice": voice, "response_format": "wav"])
        request.timeoutInterval = 20
        guard let (data, reply) = try? await server.web.data(for: request),
              (reply as? HTTPURLResponse)?.statusCode == 200, data.starts(with: Data("RIFF".utf8)) else { return nil }
        return data
    }
}
