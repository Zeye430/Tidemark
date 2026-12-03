import Foundation

/// Reads Antigravity's plan quota from `agy usage --json`. It runs no model turn.
/// Models share a 5-hour and a weekly limit per group: Gemini models, and Claude/GPT models.
enum AntigravityQuota {
    struct Reading: Equatable, Sendable {
        /// The Gemini models group.
        var gemini: Quota?
        /// The Claude and GPT models group.
        var thirdParty: Quota?
    }

    enum Failure: LocalizedError {
        case missingClient, timedOut, unavailable(String?)

        var errorDescription: String? {
            switch self {
            case .missingClient: L("agy not found; opening Antigravity once installs it")
            case .timedOut: L("%@ limit check timed out", "Antigravity")
            case .unavailable(let detail): L("Couldn’t read %@ limits; check sign-in and network", "Antigravity") + (detail.map { " (\($0))" } ?? "")
            }
        }
    }

    static var binary: String? {
        let env = ProcessInfo.processInfo.environment
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let path = (env["PATH"] ?? "").split(separator: ":").map { "\($0)/agy" }
        let candidates = [env["TIDEMARK_AGY"], UsageScanner.geminiHome.appending(path: "bin/agy").path].compactMap { $0 }
            + path + ["\(home)/.local/bin/agy", "/opt/homebrew/bin/agy", "/usr/local/bin/agy"]
        return candidates.first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    static func fetch(now: Date = .now) throws -> Reading {
        guard let binary else { throw Failure.missingClient }
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: binary)
        process.arguments = ["usage", "--json"]
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { throw Failure.missingClient }

        // Read on another thread so a large reply cannot fill the pipe and block the child.
        let collected = Collected()
        let read = DispatchSemaphore(value: 0)
        DispatchQueue.global(qos: .utility).async {
            collected.append(output.fileHandleForReading.readDataToEndOfFile())
            read.signal()
        }
        guard read.wait(timeout: .now() + 20) == .success else {
            process.terminate()
            throw Failure.timedOut
        }
        process.waitUntilExit()
        return try parse(collected.data, now: now)
    }

    static func parse(_ data: Data, now: Date = .now) throws -> Reading {
        guard let body = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            throw Failure.unavailable(nil)
        }
        let groups = ((body["command"] as? [String: Any])?["data"] as? [String: Any])?["groups"] as? [[String: Any]]
        guard let groups, !groups.isEmpty else {
            let status = body["status"] as? String
            throw Failure.unavailable(status == "SUCCESS" ? nil : status)
        }
        var reading = Reading()
        for group in groups {
            let buckets = group["buckets"] as? [[String: Any]] ?? []
            var fiveHour: QuotaWindow?
            var week: QuotaWindow?
            for bucket in buckets {
                guard let remaining = (bucket["remaining_fraction"] as? NSNumber)?.doubleValue else { continue }
                // A window that has not started reports the Unix epoch as its reset time.
                let reset = (bucket["reset_time"] as? String).flatMap(date).map(\.timeIntervalSince1970)
                let window = QuotaWindow(used: min(100, max(0, (1 - remaining) * 100)),
                                         resetsAt: reset.flatMap { $0 > 0 ? $0 : nil })
                switch bucket["window"] as? String ?? "" {
                case "5h": fiveHour = window
                case "weekly": week = window
                default: break
                }
            }
            guard fiveHour != nil || week != nil else { continue }
            let quota = Quota(observedAt: now, fiveHour: fiveHour, week: week)
            let ids = buckets.compactMap { $0["id"] as? String }
            let name = group["name"] as? String ?? ""
            if ids.contains(where: { $0.hasPrefix("gemini") }) || name.localizedCaseInsensitiveContains("gemini") {
                reading.gemini = quota
            } else {
                reading.thirdParty = quota
            }
        }
        guard reading.gemini != nil || reading.thirdParty != nil else { throw Failure.unavailable(nil) }
        return reading
    }

    private static func date(_ text: String) -> Date? {
        let plain = ISO8601DateFormatter()
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return plain.date(from: text) ?? fractional.date(from: text)
    }
}

private final class Collected: @unchecked Sendable {
    private let lock = NSLock()
    private var buffer = Data()

    func append(_ chunk: Data) {
        lock.lock()
        buffer.append(chunk)
        lock.unlock()
    }

    var data: Data {
        lock.lock()
        defer { lock.unlock() }
        return buffer
    }
}
