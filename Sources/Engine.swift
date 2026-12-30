import CryptoKit
import Foundation

/// Orbs' own engine: a copy of Outrein's, for Macs where Outrein isn't ready to answer.
/// It uses one chat model, chosen for this Mac, and one voice. Both are open models from Hugging Face.
enum Engine {
    struct File: Equatable {
        let name: String, repo: String, revision: String, folder: String, bytes: Int64, sha256: String
        var address: URL { URL(string: "https://huggingface.co/\(repo)/resolve/\(revision)/\(name)")! }
        var place: URL { Engine.folder.appendingPathComponent(folder).appendingPathComponent(name) }
        /// Files only get their final name after they have been checked.
        var isHere: Bool { FileManager.default.fileExists(atPath: place.path) }
    }
    struct Model: Equatable { let label: String; let file: File }

    // The same files Outrein offers. A revision never changes, so everyone gets exactly what was tested.
    static let small = Model(label: "Qwen3.5 4B", file: File(
        name: "Qwen3.5-4B-Q4_K_M.gguf", repo: "unsloth/Qwen3.5-4B-GGUF", revision: "e87f176479d0855a907a41277aca2f8ee7a09523",
        folder: "llm/models", bytes: 2_740_937_888, sha256: "00fe7986ff5f6b463e62455821146049db6f9313603938a70800d1fb69ef11a4"))
    static let large = Model(label: "Gemma 4 12B", file: File(
        name: "gemma-4-12b-it-qat-q4_0.gguf", repo: "google/gemma-4-12B-it-qat-q4_0-gguf", revision: "29d097773436b69ff9feafd636ab4cf873786537",
        folder: "llm/models", bytes: 6_975_879_296, sha256: "93567e57a8fe10b23569b9d9ec38cd005deedf71e29477c421a4b83f418a538b"))
    static let voice = [
        File(name: "Kokoro-82M-F32.gguf", repo: "ggml-org/Kokoro-82M-GGUF", revision: "ed4a98eab16351c7d803ff011e88267a5b036666",
             folder: "voice/models/Kokoro-82M", bytes: 61_774_240, sha256: "be19298184f1a2577eb20e4689f1e2b315cbf474c39e113f192991fef3c85c6e"),
        File(name: "mmproj-Kokoro-82M-F16.gguf", repo: "ggml-org/Kokoro-82M-GGUF", revision: "ed4a98eab16351c7d803ff011e88267a5b036666",
             folder: "voice/models/Kokoro-82M", bytes: 208_456_512, sha256: "071d20f53b7c5d64b08a24bff5dfb77c2ea0df843a7c6c2356998a735ec6929d"),
    ]

    /// Everything the engine keeps. Deleting this folder frees the space, and Orbs offers to set up again.
    static let folder = ProcessInfo.processInfo.environment["ORBS_ENGINE_DIR"].map(URL.init(fileURLWithPath:))
        ?? Look.yours.appendingPathComponent("engine")

    /// Missing only when Orbs was built on a Mac without Outrein.
    static var program: URL? {
        let url = Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/outrein")
        return FileManager.default.isExecutableFile(atPath: url.path) ? url : nil
    }

    static var isReady: Bool { (small.file.isHere || large.file.isHere) && voice.allSatisfy(\.isHere) }

    /// The one model for this Mac. The large one writes better, and is still quick when it takes
    /// no more than a quarter of the memory. That is 32 GB and up.
    static func suggestion(memory: UInt64 = ProcessInfo.processInfo.physicalMemory, free: Int64 = freeDisk) -> Model {
        for model in [large, small] where model.file.isHere { return model }
        return memory >= 32 << 30 && free > large.file.bytes + spare ? large : small
    }

    /// What is still to come for this model, with the voice.
    static func missing(for model: Model) -> [File] { (voice + [model.file]).filter { !$0.isHere } }

    /// Room to leave on the disk, so the Mac keeps working well.
    static let spare: Int64 = 5_000_000_000
    static var freeDisk: Int64 {
        let home = URL(fileURLWithPath: NSHomeDirectory())
        return (try? home.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]))?.volumeAvailableCapacityForImportantUsage ?? 0
    }
}

/// Fetches the engine's files one after another, goes on where it stopped, and checks each one.
@MainActor
final class Fetch: NSObject, URLSessionDownloadDelegate {
    enum Problem: LocalizedError {
        case damaged, refused(Int)
        var errorDescription: String? {
            switch self {
            case .damaged: "The file arrived damaged. Try again."
            case .refused(let code): "Hugging Face answered with error \(code). Try again later."
            }
        }
    }

    /// Bytes so far, out of all of them.
    var onProgress: (Int64, Int64) -> Void = { _, _ in }
    private var before: Int64 = 0, total: Int64 = 0
    private var task: URLSessionDownloadTask?
    private var waiting: CheckedContinuation<URL, Error>?
    private lazy var session = URLSession(configuration: .default, delegate: self, delegateQueue: .main)

    func get(_ files: [Engine.File]) async throws {
        before = 0
        total = files.reduce(0) { $0 + $1.bytes }
        for file in files {
            onProgress(before, total)
            let part = try await download(file)
            defer { try? FileManager.default.removeItem(at: part) }
            guard try await Self.sha256(of: part) == file.sha256 else { throw Problem.damaged }
            try FileManager.default.createDirectory(at: file.place.deletingLastPathComponent(), withIntermediateDirectories: true)
            try FileManager.default.moveItem(at: part, to: file.place)
            before += file.bytes
        }
        onProgress(total, total)
    }

    /// Stops, and keeps what has arrived for next time.
    /// Orbs may be quitting, when little else still runs, so the place is written down straight away.
    func pause(then done: @escaping () -> Void = {}) {
        guard let task, waiting != nil, let current else { return done() }
        let half = half(current)
        task.cancel { data in
            try? data?.write(to: half)
            RunLoop.main.perform(inModes: [.common, .modalPanel]) { done() }
        }
    }
    private var current: Engine.File?

    private func half(_ file: Engine.File) -> URL { Engine.folder.appendingPathComponent(file.name + ".resume") }

    private func download(_ file: Engine.File) async throws -> URL {
        try FileManager.default.createDirectory(at: Engine.folder, withIntermediateDirectories: true)
        let half = half(file)
        current = file
        let old = try? Data(contentsOf: half)
        try? FileManager.default.removeItem(at: half)
        do {
            return try await withCheckedThrowingContinuation { hand in
                waiting = hand
                task = old.map { session.downloadTask(withResumeData: $0) } ?? session.downloadTask(with: file.address)
                task?.resume()
            }
        } catch {
            if let data = (error as NSError).userInfo[NSURLSessionDownloadTaskResumeData] as? Data { try? data.write(to: half) }
            throw error
        }
    }

    nonisolated private static func sha256(of url: URL) async throws -> String {
        try await Task.detached {
            let file = try FileHandle(forReadingFrom: url)
            defer { try? file.close() }
            var hash = SHA256()
            while let part = try autoreleasepool(invoking: { try file.read(upToCount: 8 << 20) }), !part.isEmpty { hash.update(data: part) }
            return hash.finalize().map { String(format: "%02x", $0) }.joined()
        }.value
    }

    // The session calls these on the main thread.
    nonisolated func urlSession(_ s: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo place: URL) {
        MainActor.assumeIsolated {
            // The file is removed as soon as this returns, so move it first.
            let code = (downloadTask.response as? HTTPURLResponse)?.statusCode ?? 200
            guard code < 300 else { return finish(.failure(Problem.refused(code))) }
            let part = Engine.folder.appendingPathComponent(UUID().uuidString + ".part")
            finish(Result { try FileManager.default.moveItem(at: place, to: part); return part })
        }
    }

    nonisolated func urlSession(_ s: URLSession, downloadTask: URLSessionDownloadTask, didWriteData: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        MainActor.assumeIsolated { onProgress(before + totalBytesWritten, total) }
    }

    nonisolated func urlSession(_ s: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        MainActor.assumeIsolated { if let error { finish(.failure(error)) } }
    }

    private func finish(_ result: Result<URL, Error>) {
        waiting?.resume(with: result)
        waiting = nil
    }
}
