import Foundation

/// A short, human-readable name for a conversation, shown in notifications.
/// Read on demand from the client's own files and never stored.
enum SessionTitle {
    static let maxLength = 40
    /// Transcripts can be hundreds of megabytes; titles sit near the start and are re-appended
    /// as the conversation goes on, so the first and last chunks are enough.
    static let chunk = 1 << 20

    static func find(provider: Provider, id: String) -> String? {
        switch provider {
        case .claude: claude(id: id, projects: UsageScanner.claudeHome.appending(path: "projects"))
        case .codex: codex(id: id, index: UsageScanner.codexHome.appending(path: "session_index.jsonl"))
        case .gemini: nil
        }
    }

    // MARK: Claude Code

    /// `projects/<folder>/<session id>.jsonl`: a renamed title wins over the generated one,
    /// and a conversation without either is named by its first prompt.
    static func claude(id: String, projects: URL) -> String? {
        guard !id.isEmpty, !id.contains("/") else { return nil }
        let folders = (try? FileManager.default.contentsOfDirectory(atPath: projects.path)) ?? []
        for folder in folders {
            let file = projects.appending(path: folder).appending(path: "\(id).jsonl")
            if FileManager.default.fileExists(atPath: file.path) {
                let (head, tail) = ends(of: file)
                return claudeTitle(head: head, tail: tail)
            }
        }
        return nil
    }

    static func claudeTitle(head: [String], tail: [String]) -> String? {
        func last(_ kind: String, _ key: String) -> String? {
            for lines in [tail, head] {
                let found = lines.reversed().lazy
                    .filter { $0.contains("\"\(kind)\"") }
                    .compactMap { object($0) }
                    .first { $0["type"] as? String == kind }
                if let title = (found?[key] as? String).flatMap(clean) { return title }
            }
            return nil
        }
        return last("custom-title", "customTitle") ?? last("ai-title", "aiTitle") ?? firstPrompt(head)
    }

    private static func firstPrompt(_ lines: [String]) -> String? {
        for line in lines where line.contains("\"user\"") {
            guard let entry = object(line), entry["type"] as? String == "user",
                  entry["isMeta"] as? Bool != true, entry["isSidechain"] as? Bool != true,
                  entry["isCompactSummary"] as? Bool != true,
                  let message = entry["message"] as? [String: Any] else { continue }
            let texts: [String]
            if let text = message["content"] as? String {
                texts = [text]
            } else if let blocks = message["content"] as? [[String: Any]] {
                texts = blocks.filter { $0["type"] as? String == "text" }.compactMap { $0["text"] as? String }
            } else {
                continue
            }
            // Skip greetings and one-word nudges; they don't say what the conversation is about.
            if let prompt = clean(stripMarkup(texts.joined(separator: " "))), prompt.count >= 4 { return prompt }
        }
        return nil
    }

    /// Context the client wraps around a prompt (`<system-reminder>…</system-reminder>` and the
    /// like) is dropped; other tags such as pasted content keep their text.
    static func stripMarkup(_ text: String) -> String {
        var text = text
        let hidden = ["system-reminder", "ide_opened_file", "ide_selection", "command-message",
                      "command-name", "command-args", "local-command-stdout", "local-command-stderr",
                      "local-command-caveat"]
        for tag in hidden {
            text = text.replacingOccurrences(of: "<\(tag)[^>]*>[\\s\\S]*?</\(tag)>", with: " ",
                                             options: .regularExpression)
        }
        return text.replacingOccurrences(of: "</?[A-Za-z][\\w-]*[^>]*>", with: " ", options: .regularExpression)
    }

    // MARK: Codex

    /// `session_index.jsonl` gains a line whenever a thread is named or renamed.
    static func codex(id: String, index: URL) -> String? {
        guard !id.isEmpty else { return nil }
        let (head, tail) = ends(of: index)
        for line in (head + tail).reversed() where line.contains(id) {
            guard let entry = object(line), entry["id"] as? String == id else { continue }
            if let name = (entry["thread_name"] as? String).flatMap(clean) { return name }
        }
        return nil
    }

    // MARK: Helpers

    /// One line, collapsed whitespace, at most `maxLength` characters.
    static func clean(_ text: String) -> String? {
        let words = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard !words.isEmpty else { return nil }
        return words.count > maxLength ? String(words.prefix(maxLength - 1)) + "…" : words
    }

    private static func object(_ line: String) -> [String: Any]? {
        (try? JSONSerialization.jsonObject(with: Data(line.utf8))) as? [String: Any]
    }

    /// Complete lines from the first and last `chunk` bytes; the whole file once if it is small.
    /// Lines cut at a chunk edge are dropped.
    static func ends(of file: URL) -> (head: [String], tail: [String]) {
        guard let handle = try? FileHandle(forReadingFrom: file) else { return ([], []) }
        defer { try? handle.close() }
        let size = (try? handle.seekToEnd()) ?? 0
        try? handle.seek(toOffset: 0)
        if size <= UInt64(chunk * 2) {
            return (lines(handle.readData(ofLength: Int(size))), [])
        }
        var head = lines(handle.readData(ofLength: chunk))
        head.removeLast()
        try? handle.seek(toOffset: size - UInt64(chunk))
        var tail = lines(handle.readData(ofLength: chunk))
        tail.removeFirst()
        return (head, tail)
    }

    private static func lines(_ data: Data) -> [String] {
        String(decoding: data, as: UTF8.self).split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    }
}
