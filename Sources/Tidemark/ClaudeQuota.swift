import Foundation

enum ClaudeQuota {
    enum Failure: LocalizedError {
        case helperMissing, clientMissing, untrustedDirectory, unavailable

        var errorDescription: String? {
            switch self {
            case .helperMissing: L("未找到 Claude 额度读取脚本")
            case .clientMissing: L("未找到 %@ CLI", "Claude Code")
            case .untrustedDirectory: L("Claude 需要信任工作区，请在终端运行一次 Claude 以同步额度")
            case .unavailable: L("无法读取 Claude 额度，请重试或运行 /usage")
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
