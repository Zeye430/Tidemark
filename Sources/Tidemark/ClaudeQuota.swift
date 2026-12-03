import Foundation

enum ClaudeQuota {
    enum Failure: LocalizedError {
        case helperMissing, clientMissing, untrustedDirectory, unavailable

        var errorDescription: String? {
            switch self {
            case .helperMissing: L("Claude usage helper not found")
            case .clientMissing: L("%@ CLI not found", "Claude Code")
            case .untrustedDirectory: L("Claude needs workspace trust. Run Claude in a terminal once to sync usage.")
            case .unavailable: L("Couldn’t read Claude usage. Retry or run /usage.")
            }
        }
    }

    static func fetch() throws -> Quota {
        guard let helper = Bundle.main.url(forResource: "claude-usage", withExtension: "py") else {
            throw Failure.helperMissing
        }
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        process.arguments = [helper.path]
        process.currentDirectoryURL = Bundle.main.bundleURL.deletingLastPathComponent()
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        if process.terminationStatus == 2 { throw Failure.clientMissing }
        if process.terminationStatus == 3 { throw Failure.untrustedDirectory }
        guard process.terminationStatus == 0,
              let payload = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let quota = Quota.claude(payload) else { throw Failure.unavailable }
        return quota
    }
}
