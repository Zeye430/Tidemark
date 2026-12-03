import Foundation

enum Hook {
    static func run(_ arguments: [String]) {
        let data = FileHandle.standardInput.readDataToEndOfFile()
        let payload = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]

        switch arguments.first {
        case "--hook":
            guard let provider = arguments.dropFirst().first.flatMap(Provider.init(rawValue:)),
                  let event = SessionEvent.read(payload, provider: provider) else { return }
            // Tool events only mean "still working", and they are most of the traffic.
            // One file per session is overwritten instead of adding a file per tool call.
            let name = ["PreToolUse", "PostToolUse"].contains(event.event)
                ? "tool-\(provider.rawValue)-\(safeName(event.id)).json"
                : "\(UUID().uuidString).json"
            try? Storage.put(event, in: Storage.events, name: name)
            pruneIfDue()
        case "--claude-status":
            if let quota = Quota.claude(payload), let id = payload["session_id"] as? String,
               let session = UUID(uuidString: id) {
                let name = "claude-\(session.uuidString).json"
                let existing = Storage.read(Quota.self, at: Storage.quotas.appending(path: name))
                if let existing,
                   existing.fiveHour?.used == quota.fiveHour?.used,
                   existing.fiveHour?.resetsAt == quota.fiveHour?.resetsAt,
                   existing.week?.used == quota.week?.used,
                   existing.week?.resetsAt == quota.week?.resetsAt {
                    // Idle status-line redraws can repeat the same cached provider payload.
                } else {
                    try? Storage.put(quota, in: Storage.quotas, name: name)
                }
            }
            if let previous = arguments.dropFirst().first {
                forwardStatusLine(data: data, command: previous)
            }
        default: break
        }
    }

    private static func safeName(_ id: String) -> String {
        String(id.unicodeScalars.map { CharacterSet.alphanumerics.contains($0) || $0 == "-" ? Character($0) : "_" }
            .prefix(80))
    }

    /// Hooks keep firing while the panel is closed, so they also clear out old events.
    /// A marker file limits the directory scan to once every few hours.
    static func pruneIfDue(now: Date = .now) {
        let marker = Storage.directory.appending(path: ".last-prune")
        let last = (try? marker.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        guard last.map({ now.timeIntervalSince($0) > 6 * 3600 }) ?? true else { return }
        FileManager.default.createFile(atPath: marker.path, contents: nil)
        prune(now: now)
    }

    static func prune(now: Date = .now) {
        let rules: [(URL, TimeInterval)] = [(Storage.events, 86_400), (Storage.quotas, 7 * 86_400)]
        for (directory, age) in rules {
            for file in Storage.files(at: directory) {
                let modified = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
                if let modified, now.timeIntervalSince(modified) > age {
                    try? FileManager.default.removeItem(at: file)
                }
            }
        }
    }

    private static func forwardStatusLine(data: Data, command: String) {
        let process = Process()
        let input = Pipe()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", command]
        process.standardInput = input
        process.standardOutput = FileHandle.standardOutput
        process.standardError = FileHandle.standardError
        do {
            try process.run()
            try? input.fileHandleForWriting.write(contentsOf: data)
            try? input.fileHandleForWriting.close()
            process.waitUntilExit()
        } catch {
            try? input.fileHandleForWriting.close()
        }
    }
}
