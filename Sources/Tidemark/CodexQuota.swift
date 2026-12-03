import Foundation

enum CodexQuota {
    enum Failure: LocalizedError {
        case missingClient, timedOut, unavailable

        var errorDescription: String? {
            switch self {
            case .missingClient: L("%@ CLI not found", "Codex")
            case .timedOut: L("%@ limit check timed out", "Codex")
            case .unavailable: L("Couldn’t read %@ limits; check sign-in and network", "Codex")
            }
        }
    }

    static func fetch() throws -> Quota {
        let env = ProcessInfo.processInfo.environment
        let path = (env["PATH"] ?? "").split(separator: ":").map { "\($0)/codex" }
        let candidates = [
            env["TIDEMARK_CODEX"],
            "/Applications/ChatGPT.app/Contents/Resources/codex-cli/bin/codex",
            "/Applications/Codex.app/Contents/Resources/codex"
        ].compactMap { $0 } + path + ["/opt/homebrew/bin/codex", "/usr/local/bin/codex"]
        let binaries = NSOrderedSet(array: candidates).array.compactMap { $0 as? String }
            .filter { FileManager.default.isExecutableFile(atPath: $0) }
        guard !binaries.isEmpty else { throw Failure.missingClient }
        // Only retry another executable if the current one cannot start or speak JSON-RPC.
        for binary in binaries {
            if let quota = try request(binary: binary) { return quota }
        }
        throw Failure.unavailable
    }

    private static func request(binary: String) throws -> Quota? {
        let server = Process()
        let input = Pipe()
        let output = Pipe()
        server.executableURL = URL(fileURLWithPath: binary)
        server.arguments = ["app-server", "--listen", "stdio://"]
        server.standardInput = input
        server.standardOutput = output
        server.standardError = FileHandle.nullDevice
        do { try server.run() } catch { return nil }

        let response = DispatchSemaphore(value: 0)
        let reader = CodexReply(input: input.fileHandleForWriting, response: response)
        output.fileHandleForReading.readabilityHandler = { reader.receive($0.availableData) }
        defer {
            output.fileHandleForReading.readabilityHandler = nil
            try? input.fileHandleForWriting.close()
            if server.isRunning { server.terminate() }
        }

        try reader.send(["id": 0, "method": "initialize", "params": [
            "clientInfo": ["name": "tidemark", "title": "Tidemark", "version": "0.1.0"]
        ]])
        guard response.wait(timeout: .now() + 12) == .success else { throw Failure.timedOut }
        return try reader.result()
    }
}

// The serial FileHandle callback parses frames. The semaphore publishes its first terminal result.
private final class CodexReply: @unchecked Sendable {
    let input: FileHandle
    let response: DispatchSemaphore
    private var buffer = Data()
    private var terminal: Result<Quota?, Error>?

    init(input: FileHandle, response: DispatchSemaphore) {
        self.input = input
        self.response = response
    }

    func send(_ object: [String: Any]) throws {
        var data = try JSONSerialization.data(withJSONObject: object)
        data.append(0x0a)
        try input.write(contentsOf: data)
    }

    func result() throws -> Quota? { try terminal?.get() }

    func receive(_ data: Data) {
        guard terminal == nil else { return }
        guard !data.isEmpty else { return finish(.success(nil)) }
        buffer.append(data)
        while terminal == nil, let breakAt = buffer.firstIndex(of: 0x0a) {
            let line = Data(buffer[..<breakAt])
            buffer.removeSubrange(...breakAt)
            guard let body = (try? JSONSerialization.jsonObject(with: line)) as? [String: Any] else { continue }
            switch body["id"] as? Int {
            case 0:
                guard body["result"] != nil else { return finish(.success(nil)) }
                do {
                    try send(["method": "initialized", "params": [:] as [String: Any]])
                    try send(["id": 1, "method": "account/rateLimits/read"])
                } catch { finish(.failure(error)) }
            case 1:
                guard let result = body["result"] as? [String: Any], let quota = Quota.codex(result) else {
                    return finish(.failure(CodexQuota.Failure.unavailable))
                }
                finish(.success(quota))
            default: break
            }
        }
    }

    private func finish(_ value: Result<Quota?, Error>) {
        terminal = value
        response.signal()
    }
}
