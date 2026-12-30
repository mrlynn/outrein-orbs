import Foundation

/// Runs one of Outrein's models on this Mac, with the program that comes with Outrein.
/// Only this Mac can reach it, it needs a password that only Orbs knows, and it can't go online.
@MainActor
final class LocalServer {
    static let program = URL(fileURLWithPath: "/Applications/Outrein.app/Contents/MacOS/llama-server")
    static var isInstalled: Bool { FileManager.default.isExecutableFile(atPath: program.path) }

    private let options: () -> [String]?         // nil when the model isn't on this Mac
    private let firstWord: (LocalServer) async -> Bool
    private var lifeline: Pipe?                  // the program stops as soon as this closes
    private var address = ""
    private let key = UUID().uuidString
    private var starting: Task<Void, Never>?
    private var lastUsed = Date()
    private(set) var isUp = false

    let web: URLSession = {
        let quiet = URLSessionConfiguration.ephemeral
        quiet.connectionProxyDictionary = [:]    // straight to this Mac, never through a proxy
        quiet.timeoutIntervalForRequest = 60
        return URLSession(configuration: quiet)
    }()

    /// `firstWord` asks for something tiny, which gets the model into memory.
    init(options: @escaping () -> [String]?, firstWord: @escaping (LocalServer) async -> Bool) {
        self.options = options
        self.firstWord = firstWord
    }

    /// Gets everything loaded ahead of time, also when the program freed its memory after a quiet spell.
    func warmUp() {
        Task {
            guard await ready(within: 60), lastUsed.timeIntervalSinceNow < -590 else { return }
            _ = await firstWord(self)
        }
    }

    /// Starts the program if needed, and waits until it can be used. False if that takes too long.
    /// Loading carries on in that case, so it may be ready the next time.
    func ready(within seconds: Double) async -> Bool {
        if starting == nil {
            starting = Task {
                isUp = await start()
                if !isUp, !Task.isCancelled { quit() }
            }
        }
        let end = Date().addingTimeInterval(seconds)
        while !isUp, starting != nil, !Task.isCancelled, Date() < end { try? await Task.sleep(for: .milliseconds(30)) }
        return isUp
    }

    func quit() {
        starting?.cancel()
        starting = nil
        try? lifeline?.fileHandleForWriting.close()
        lifeline = nil
        isUp = false
    }

    func request(_ path: String, _ body: [String: Any]) -> URLRequest {
        var request = URLRequest(url: URL(string: address + path)!)
        request.httpMethod = "POST"
        lastUsed = Date()
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        return request
    }

    private func start() async -> Bool {
        guard Self.isInstalled, let options = options(), let port = Self.freePort() else { return false }
        let run = Process(), life = Pipe()
        // A small helper starts the program and stops it when Orbs is gone, even after a crash.
        run.executableURL = URL(fileURLWithPath: "/bin/sh")
        run.arguments = ["-c", #""$@" </dev/null & cat >/dev/null; kill $!"#, "sh", Self.program.path,
                         "--host", "127.0.0.1", "--port", "\(port)", "--offline", "--no-webui", "--parallel", "1",
                         "--sleep-idle-seconds", "600"] + options     // frees its memory after ten quiet minutes
        run.environment = ProcessInfo.processInfo.environment.merging(["LLAMA_API_KEY": key]) { $1 }
        run.standardInput = life
        run.standardOutput = FileHandle.nullDevice
        run.standardError = FileHandle.nullDevice
        do { try run.run() } catch { return false }
        lifeline = life
        address = "http://127.0.0.1:\(port)"
        for _ in 0..<600 {                               // up to a minute, the first time ever
            if Task.isCancelled { return false }
            if let (_, reply) = try? await web.data(from: URL(string: address + "/health")!),
               (reply as? HTTPURLResponse)?.statusCode == 200 { return await firstWord(self) }
            try? await Task.sleep(for: .milliseconds(100))
        }
        return false
    }

    /// Asks the Mac for a port nobody is using.
    private static func freePort() -> UInt16? {
        let s = socket(AF_INET, SOCK_STREAM, 0)
        guard s >= 0 else { return nil }
        defer { close(s) }
        var a = sockaddr_in()
        a.sin_family = sa_family_t(AF_INET)
        a.sin_addr.s_addr = inet_addr("127.0.0.1")
        var size = socklen_t(MemoryLayout<sockaddr_in>.size)
        return withUnsafeMutablePointer(to: &a) { p in
            p.withMemoryRebound(to: sockaddr.self, capacity: 1) { q in
                bind(s, q, size) == 0 && getsockname(s, q, &size) == 0
            }
        } ? UInt16(bigEndian: a.sin_port) : nil
    }
}
