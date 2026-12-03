import Foundation
import SQLite3

/// Token counts in the shape both providers can be mapped onto.
/// `input` never includes cached tokens; cache reads and writes are separate.
struct TokenCounts: Codable, Equatable, Sendable {
    var input = 0
    var output = 0
    var cacheWrite5m = 0
    var cacheWrite1h = 0
    var cacheRead = 0
    var requests = 0

    var cacheWrite: Int { cacheWrite5m + cacheWrite1h }
    var fresh: Int { input + output }
    var total: Int { input + output + cacheWrite + cacheRead }

    static func + (lhs: Self, rhs: Self) -> Self {
        Self(input: lhs.input + rhs.input, output: lhs.output + rhs.output,
             cacheWrite5m: lhs.cacheWrite5m + rhs.cacheWrite5m,
             cacheWrite1h: lhs.cacheWrite1h + rhs.cacheWrite1h,
             cacheRead: lhs.cacheRead + rhs.cacheRead, requests: lhs.requests + rhs.requests)
    }

    static func += (lhs: inout Self, rhs: Self) { lhs = lhs + rhs }
}

// MARK: - Pricing

/// Dollars per million tokens.
struct ModelPrice: Codable, Equatable, Sendable {
    var input: Double
    var output: Double
    var cacheWrite5m: Double
    var cacheWrite1h: Double
    var cacheRead: Double

    func cost(_ counts: TokenCounts) -> Double {
        (Double(counts.input) * input + Double(counts.output) * output
            + Double(counts.cacheWrite5m) * cacheWrite5m + Double(counts.cacheWrite1h) * cacheWrite1h
            + Double(counts.cacheRead) * cacheRead) / 1_000_000
    }
}

/// API list prices used to estimate what subscription usage would cost on the API.
/// Users can add or override models in `pricing.json` in the Tidemark data directory.
struct Pricing: Sendable {
    // Anthropic first-party API rates, checked 2026-12-03.
    static let builtIn: [String: ModelPrice] = [
        "claude-fable-5-2": .init(input: 8, output: 40, cacheWrite5m: 10, cacheWrite1h: 16, cacheRead: 0.20),
        "claude-mythos-5-2": .init(input: 8, output: 40, cacheWrite5m: 10, cacheWrite1h: 16, cacheRead: 0.20),
        "claude-fable-5-1": .init(input: 10, output: 50, cacheWrite5m: 12.5, cacheWrite1h: 20, cacheRead: 0.25),
        "claude-fable-5": .init(input: 10, output: 50, cacheWrite5m: 12.5, cacheWrite1h: 20, cacheRead: 1),
        "claude-opus-5-5": .init(input: 4, output: 20, cacheWrite5m: 5, cacheWrite1h: 8, cacheRead: 0.20),
        "claude-opus-5": .init(input: 5, output: 25, cacheWrite5m: 6.25, cacheWrite1h: 10, cacheRead: 0.50),
        "claude-opus-4": .init(input: 5, output: 25, cacheWrite5m: 6.25, cacheWrite1h: 10, cacheRead: 0.50),
        "claude-sonnet-5-5": .init(input: 2, output: 10, cacheWrite5m: 2.5, cacheWrite1h: 4, cacheRead: 0.10),
        "claude-sonnet-5": .init(input: 2, output: 10, cacheWrite5m: 2.5, cacheWrite1h: 4, cacheRead: 0.20),
        "claude-sonnet-4": .init(input: 3, output: 15, cacheWrite5m: 3.75, cacheWrite1h: 6, cacheRead: 0.30),
        "claude-haiku-5-5": .init(input: 0.10, output: 0.50, cacheWrite5m: 0.125, cacheWrite1h: 0.20, cacheRead: 0.01),
        "claude-haiku-4": .init(input: 1, output: 5, cacheWrite5m: 1.25, cacheWrite1h: 2, cacheRead: 0.10),
        // Gemini API Standard tier, checked 2026-12-03. Output includes thinking tokens.
        // Caching is implicit with no write price, so writes are billed as input.
        "gemini-4-carbon": .init(input: 4, output: 20, cacheWrite5m: 4, cacheWrite1h: 4, cacheRead: 0.20),
        "gemini-4-argon": .init(input: 4, output: 20, cacheWrite5m: 4, cacheWrite1h: 4, cacheRead: 0.20),
        "gemini-4-neon": .init(input: 3, output: 15, cacheWrite5m: 3, cacheWrite1h: 3, cacheRead: 0.15),
        "gemini-4-hydrogen": .init(input: 1.5, output: 7.5, cacheWrite5m: 1.5, cacheWrite1h: 1.5, cacheRead: 0.075),
        "gemini-3.1-pro-preview": .init(input: 2, output: 12, cacheWrite5m: 2, cacheWrite1h: 2, cacheRead: 0.20),
        "gemini-3.8-flash": .init(input: 0.75, output: 3.75, cacheWrite5m: 0.75, cacheWrite1h: 0.75, cacheRead: 0.075),
        "gemini-3.6-flash": .init(input: 0.75, output: 3.75, cacheWrite5m: 0.75, cacheWrite1h: 0.75, cacheRead: 0.075),
        "gemini-3.5-flash-lite": .init(input: 0.30, output: 2.5, cacheWrite5m: 0.30, cacheWrite1h: 0.30, cacheRead: 0.03),
        "gemini-3.1-flash-lite": .init(input: 0.25, output: 1.5, cacheWrite5m: 0.25, cacheWrite1h: 0.25, cacheRead: 0.025),
        "gemini-3-flash-preview": .init(input: 0.5, output: 3, cacheWrite5m: 0.5, cacheWrite1h: 0.5, cacheRead: 0.05),
    ]

    let table: [String: ModelPrice]

    static var file: URL { Storage.directory.appending(path: "pricing.json") }

    static func load() -> Pricing {
        var table = builtIn
        if let custom = Storage.read([String: ModelPrice].self, at: file) {
            table.merge(custom) { _, user in user }
        }
        return Pricing(table: table)
    }

    /// Exact id first, then the longest table key the id starts with (`claude-opus-4-8` → `claude-opus-4`).
    func price(for model: String) -> ModelPrice? {
        let id = Self.normalize(model)
        if let exact = table[id] { return exact }
        return table.filter { id.hasPrefix($0.key + "-") }.max { $0.key.count < $1.key.count }?.value
    }

    /// Drops context suffixes like `[1m]` and trailing date stamps like `-20251001`.
    static func normalize(_ model: String) -> String {
        var id = model.lowercased()
        if let bracket = id.firstIndex(of: "[") { id = String(id[..<bracket]) }
        if let dash = id.lastIndex(of: "-"), id[id.index(after: dash)...].count == 8,
           id[id.index(after: dash)...].allSatisfy(\.isNumber) { id = String(id[..<dash]) }
        return id
    }
}

// MARK: - Index persisted between launches

struct UsageBucketKey: Hashable, Sendable {
    let day: String
    let model: String
    let cwd: String

    var encoded: String { [day, model, cwd].joined(separator: "\t") }

    init(day: String, model: String, cwd: String) {
        self.day = day
        self.model = model
        self.cwd = cwd
    }

    init?(encoded: String) {
        let parts = encoded.split(separator: "\t", maxSplits: 2, omittingEmptySubsequences: false)
        guard parts.count == 3 else { return nil }
        self.init(day: String(parts[0]), model: String(parts[1]), cwd: String(parts[2]))
    }
}

/// What has been counted from one transcript file. Replacing a file's state replaces its contribution,
/// so a rewritten or truncated file can be rescanned without double counting.
struct UsageFileState: Codable, Sendable {
    var provider: Provider
    var session: String
    var offset: UInt64 = 0
    var size: UInt64 = 0
    var modified: Double = 0
    /// Encoded `UsageBucketKey` → counts.
    var buckets: [String: TokenCounts] = [:]
    /// Most recent dedupe keys. Claude writes one line per content block with the same usage.
    var recent: [String] = []
    // Codex rollout context.
    var cwd: String?
    var model: String?
    var turnModels: [String: String] = [:]
    var hasRecords = false
    var fallback: [String: TokenCounts] = [:]
    var lastTotal: [String: Int]?

    var counted: [String: TokenCounts] { provider == .codex && !hasRecords ? fallback : buckets }
}

struct UsageIndex: Codable, Sendable {
    static let version = 1
    var version = UsageIndex.version
    var files: [String: UsageFileState] = [:]

    static var file: URL { Storage.directory.appending(path: "usage-index.json") }

    static func load() -> UsageIndex {
        guard let index = Storage.read(UsageIndex.self, at: file), index.version == version else { return UsageIndex() }
        return index
    }

    func save() throws {
        try FileManager.default.createDirectory(at: Storage.directory, withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        try JSONEncoder().encode(self).write(to: Self.file, options: .atomic)
    }
}

// MARK: - Rows the UI aggregates

struct UsageRow: Sendable, Equatable {
    let provider: Provider
    let session: String
    let day: String
    let model: String
    let cwd: String
    let counts: TokenCounts
    let cost: Double?

    var project: String {
        let name = URL(fileURLWithPath: cwd).lastPathComponent
        return cwd.isEmpty || name.isEmpty ? provider.title : name
    }
}

// MARK: - Scanner

enum UsageScanner {
    static let retentionDays = 62

    struct Source {
        let provider: Provider
        let root: URL
        var hidden = false
        var accepts: @Sendable (URL) -> Bool = { $0.pathExtension == "jsonl" }
    }

    static var sources: [Source] {
        let env = ProcessInfo.processInfo.environment
        let home = FileManager.default.homeDirectoryForCurrentUser
        let claude = env["CLAUDE_CONFIG_DIR"].map { URL(fileURLWithPath: $0) } ?? home.appending(path: ".claude")
        let codex = env["CODEX_HOME"].map { URL(fileURLWithPath: $0) } ?? home.appending(path: ".codex")
        let gemini = geminiHome
        return [
            Source(provider: .claude, root: claude.appending(path: "projects")),
            Source(provider: .codex, root: codex.appending(path: "sessions")),
            Source(provider: .codex, root: codex.appending(path: "archived_sessions")),
            // Gemini CLI: tmp/<project hash>/chats/session-*.jsonl (older versions wrote .json).
            Source(provider: .gemini, root: gemini.appending(path: "tmp")) { url in
                ["jsonl", "json"].contains(url.pathExtension) && url.path.contains("/chats/")
            },
        ] + antigravityDirectories(in: gemini).map {
            // Antigravity keeps one transcript per conversation, whichever app (standalone, IDE,
            // VS Code extension) drove the shared agy backend.
            Source(provider: .gemini, root: $0.appending(path: "brain"), hidden: true, accepts: isAntigravityTranscript)
        }
    }

    /// `antigravity`, `antigravity-ide` and any later install folder. The backup folder repeats them.
    static func antigravityDirectories(in gemini: URL) -> [URL] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: gemini.path)) ?? []
        return names.filter { $0.hasPrefix("antigravity") && !$0.hasSuffix("-backup") }.sorted()
            .map { gemini.appending(path: $0) }
    }

    static var geminiHome: URL {
        ProcessInfo.processInfo.environment["GEMINI_HOME"].map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.homeDirectoryForCurrentUser.appending(path: ".gemini")
    }

    /// Conversation id → the first workspace folder the conversation was opened in,
    /// read from each install's `conversation_summaries.db`.
    static func antigravityWorkspaces() -> [String: String] {
        var result: [String: String] = [:]
        for directory in antigravityDirectories(in: geminiHome) {
            let file = directory.appending(path: "conversation_summaries.db")
            guard FileManager.default.fileExists(atPath: file.path) else { continue }
            var db: OpaquePointer?
            defer { sqlite3_close(db) }
            // The file is in WAL mode. Read-only connections cannot create the -shm file, so when agy
            // is not running (no -wal file, everything checkpointed) open it as immutable instead.
            let live = FileManager.default.fileExists(atPath: file.path + "-wal")
            let name = live ? file.path : file.absoluteString + "?immutable=1"
            guard sqlite3_open_v2(name, &db, SQLITE_OPEN_READONLY | SQLITE_OPEN_URI, nil) == SQLITE_OK else { continue }
            sqlite3_busy_timeout(db, 500)
            var statement: OpaquePointer?
            defer { sqlite3_finalize(statement) }
            let query = "select conversation_id, workspace_uris from conversation_summaries"
            guard sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK else { continue }
            while sqlite3_step(statement) == SQLITE_ROW {
                guard let id = sqlite3_column_text(statement, 0), let uris = sqlite3_column_text(statement, 1),
                      let list = try? JSONSerialization.jsonObject(with: Data(String(cString: uris).utf8)) as? [String],
                      let first = list.first, let url = URL(string: first), url.isFileURL else { continue }
                result[String(cString: id)] = url.path
            }
        }
        return result
    }

    @Sendable static func isAntigravityTranscript(_ url: URL) -> Bool {
        url.lastPathComponent == "transcript_full.jsonl" && url.deletingLastPathComponent().lastPathComponent == "logs"
    }

    static func dayString(_ date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// Brings the index up to date and returns whether anything changed.
    @discardableResult
    static func update(_ index: inout UsageIndex, now: Date = .now) -> Bool {
        let cutoff = now.addingTimeInterval(-Double(retentionDays) * 86_400)
        let cutoffDay = dayString(cutoff)
        var present: Set<String> = []
        var changed = false

        for source in sources {
            for (url, size, modified) in transcripts(under: source.root, hidden: source.hidden, accepts: source.accepts) where modified >= cutoff {
                let path = url.path
                present.insert(path)
                var state = index.files[path] ?? UsageFileState(provider: source.provider,
                                                                  session: sessionID(for: url, provider: source.provider))
                if state.size == size && state.modified == modified.timeIntervalSince1970 { continue }
                if size < state.offset || source.provider == .gemini {
                    state = UsageFileState(provider: source.provider, session: state.session)
                }
                if source.provider == .gemini {
                    readGemini(url, into: &state, cutoffDay: cutoffDay)
                } else {
                    read(url, into: &state, cutoffDay: cutoffDay)
                }
                state.size = size
                state.modified = modified.timeIntervalSince1970
                index.files[path] = state
                changed = true
            }
        }

        for path in index.files.keys where !present.contains(path) {
            index.files[path] = nil
            changed = true
        }
        for (path, state) in index.files {
            let kept = state.buckets.filter { $0.key >= cutoffDay }
            let keptFallback = state.fallback.filter { $0.key >= cutoffDay }
            if kept.count != state.buckets.count || keptFallback.count != state.fallback.count {
                index.files[path]?.buckets = kept
                index.files[path]?.fallback = keptFallback
                changed = true
            }
        }
        return changed
    }

    static let antigravityProject = "Antigravity"

    /// `workspaces` maps Antigravity conversations to their project folder; the rest stay under "Antigravity".
    static func rows(from index: UsageIndex, pricing: Pricing, workspaces: [String: String] = [:]) -> [UsageRow] {
        // A Gemini conversation can exist under more than one Antigravity install; count the fullest copy.
        var gemini: [String: UsageFileState] = [:]
        var states: [UsageFileState] = []
        for state in index.files.values {
            guard state.provider == .gemini else {
                states.append(state)
                continue
            }
            let size = state.buckets.values.reduce(0) { $0 + $1.total }
            if let kept = gemini[state.session], kept.buckets.values.reduce(0, { $0 + $1.total }) >= size { continue }
            gemini[state.session] = state
        }
        states += gemini.values
        return states.flatMap { state in
            state.counted.compactMap { encoded, counts -> UsageRow? in
                guard let key = UsageBucketKey(encoded: encoded) else { return nil }
                var cwd = key.cwd
                if cwd == antigravityProject, let workspace = workspaces[state.session] { cwd = workspace }
                return UsageRow(provider: state.provider, session: state.session, day: key.day,
                                model: key.model, cwd: cwd, counts: counts,
                                cost: pricing.price(for: key.model)?.cost(counts))
            }
        }
    }

    private static func transcripts(under root: URL, hidden: Bool, accepts: (URL) -> Bool) -> [(URL, UInt64, Date)] {
        let keys: [URLResourceKey] = [.fileSizeKey, .contentModificationDateKey, .isRegularFileKey]
        guard let walker = FileManager.default.enumerator(at: root, includingPropertiesForKeys: keys,
                                                          options: hidden ? [] : [.skipsHiddenFiles]) else { return [] }
        var found: [(URL, UInt64, Date)] = []
        for case let url as URL in walker where accepts(url) {
            guard let values = try? url.resourceValues(forKeys: Set(keys)), values.isRegularFile == true,
                  let size = values.fileSize, let modified = values.contentModificationDate else { continue }
            found.append((url, UInt64(size), modified))
        }
        return found
    }

    /// Claude: `<project>/<session>.jsonl` or `<project>/<session>/subagents/<agent>.jsonl`.
    /// Codex: `rollout-<timestamp>-<thread id>.jsonl`.
    static func sessionID(for url: URL, provider: Provider) -> String {
        let stem = url.deletingPathExtension().lastPathComponent
        switch provider {
        case .claude:
            let parent = url.deletingLastPathComponent()
            if parent.lastPathComponent == "subagents" {
                return parent.deletingLastPathComponent().lastPathComponent
            }
            return stem
        case .codex:
            // The thread id is the trailing UUID (36 characters).
            return stem.count >= 36 ? String(stem.suffix(36)) : stem
        case .gemini:
            if isAntigravityTranscript(url) {
                // brain/<conversation>/.system_generated/logs/transcript_full.jsonl
                return url.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().lastPathComponent
            }
            return stem
        }
    }

    // MARK: Reading

    private static let newline = UInt8(ascii: "\n")
    private static let chunk = 4 << 20

    private static func read(_ url: URL, into state: inout UsageFileState, cutoffDay: String) {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return }
        defer { try? handle.close() }
        do { try handle.seek(toOffset: state.offset) } catch { return }
        var pending = Data()
        while true {
            guard let data = try? handle.read(upToCount: chunk), !data.isEmpty else { break }
            pending.append(data)
            var start = pending.startIndex
            while let end = pending[start...].firstIndex(of: newline) {
                if end > start {
                    process(line: pending[start..<end], state: &state, cutoffDay: cutoffDay)
                }
                start = pending.index(after: end)
            }
            state.offset += UInt64(start - pending.startIndex)
            pending = Data(pending[start...])
        }
        if state.recent.count > 256 { state.recent.removeFirst(state.recent.count - 256) }
    }

    private static func process(line: Data, state: inout UsageFileState, cutoffDay: String) {
        switch state.provider {
        case .claude:
            guard line.range(of: Marker.usage) != nil, line.range(of: Marker.assistant) != nil else { return }
            claudeLine(line, state: &state, cutoffDay: cutoffDay)
        case .codex:
            if line.range(of: Marker.usageRecord) != nil || line.range(of: Marker.tokenCount) != nil
                || line.range(of: Marker.turnContext) != nil || line.range(of: Marker.sessionMeta) != nil {
                codexLine(line, state: &state, cutoffDay: cutoffDay)
            }
        case .gemini:
            break // Read whole by readGemini.
        }
    }

    private enum Marker {
        static let usage = Data("\"usage\"".utf8)
        static let assistant = Data("\"assistant\"".utf8)
        static let usageRecord = Data("\"token_usage_record\"".utf8)
        static let tokenCount = Data("\"token_count\"".utf8)
        static let turnContext = Data("\"turn_context\"".utf8)
        static let sessionMeta = Data("\"session_meta\"".utf8)
    }

    private static func object(_ line: Data) -> [String: Any]? {
        (try? JSONSerialization.jsonObject(with: line)) as? [String: Any]
    }

    private static let isoFractional: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()
    private static let iso = ISO8601DateFormatter()

    private static func day(from value: Any?) -> String? {
        guard let text = value as? String,
              let date = isoFractional.date(from: text) ?? iso.date(from: text) else { return nil }
        return dayString(date)
    }

    private static func int(_ value: Any?) -> Int { (value as? NSNumber)?.intValue ?? 0 }

    private static func claudeLine(_ line: Data, state: inout UsageFileState, cutoffDay: String) {
        guard let body = object(line), body["type"] as? String == "assistant",
              let message = body["message"] as? [String: Any],
              let usage = message["usage"] as? [String: Any],
              let model = message["model"] as? String, !model.hasPrefix("<"),
              let day = day(from: body["timestamp"]), day >= cutoffDay else { return }
        let key = "\(message["id"] as? String ?? "")|\(body["requestId"] as? String ?? "")"
        if key != "|" {
            if state.recent.contains(key) { return }
            state.recent.append(key)
        }
        let written = int(usage["cache_creation_input_tokens"])
        let hour = min(written, int((usage["cache_creation"] as? [String: Any])?["ephemeral_1h_input_tokens"]))
        let counts = TokenCounts(input: int(usage["input_tokens"]), output: int(usage["output_tokens"]),
                                 cacheWrite5m: written - hour, cacheWrite1h: hour,
                                 cacheRead: int(usage["cache_read_input_tokens"]), requests: 1)
        guard counts.total > 0 else { return }
        let bucket = UsageBucketKey(day: day, model: Pricing.normalize(model), cwd: body["cwd"] as? String ?? "")
        state.buckets[bucket.encoded, default: TokenCounts()] += counts
    }

    /// OpenAI usage reports `input_tokens` including cached tokens.
    private static func codexCounts(_ usage: [String: Any]) -> TokenCounts {
        let input = int(usage["input_tokens"])
        let cached = int(usage["cached_input_tokens"])
        let written = int(usage["cache_write_input_tokens"])
        return TokenCounts(input: max(0, input - cached - written), output: int(usage["output_tokens"]),
                           cacheWrite5m: written, cacheRead: cached, requests: 1)
    }

    private static func codexLine(_ line: Data, state: inout UsageFileState, cutoffDay: String) {
        guard let body = object(line), let payload = body["payload"] as? [String: Any] else { return }
        let type = body["type"] as? String
        if type == "session_meta" {
            if let cwd = payload["cwd"] as? String { state.cwd = cwd }
            return
        }
        if type == "turn_context" {
            if let model = payload["model"] as? String {
                state.model = model
                if let turn = payload["turn_id"] as? String { state.turnModels[turn] = model }
                if state.turnModels.count > 64 { state.turnModels = [turn(payload): model] }
            }
            if let cwd = payload["cwd"] as? String { state.cwd = cwd }
            return
        }
        guard let day = day(from: body["timestamp"]), day >= cutoffDay else { return }

        if type == "token_usage_record", let usage = payload["usage"] as? [String: Any] {
            let key = payload["response_id"] as? String ?? ""
            if !key.isEmpty {
                if state.recent.contains(key) { return }
                state.recent.append(key)
            }
            state.hasRecords = true
            let model = (payload["turn_id"] as? String).flatMap { state.turnModels[$0] } ?? state.model ?? "codex"
            let bucket = UsageBucketKey(day: day, model: Pricing.normalize(model), cwd: state.cwd ?? "")
            state.buckets[bucket.encoded, default: TokenCounts()] += codexCounts(usage)
            return
        }

        // Older rollouts only carry cumulative `token_count` events; count the change in the running total.
        guard type == "event_msg", payload["type"] as? String == "token_count",
              let info = payload["info"] as? [String: Any],
              let total = info["total_token_usage"] as? [String: Any] else { return }
        let fields = ["input_tokens", "cached_input_tokens", "cache_write_input_tokens", "output_tokens"]
        let current = Dictionary(uniqueKeysWithValues: fields.map { ($0, int(total[$0])) })
        let previous = state.lastTotal ?? [:]
        guard current != previous else { return }
        state.lastTotal = current
        var delta: [String: Any] = [:]
        for field in fields { delta[field] = max(0, current[field, default: 0] - previous[field, default: 0]) }
        let bucket = UsageBucketKey(day: day, model: Pricing.normalize(state.model ?? "codex"), cwd: state.cwd ?? "")
        state.fallback[bucket.encoded, default: TokenCounts()] += codexCounts(delta)
    }

    private static func turn(_ payload: [String: Any]) -> String { payload["turn_id"] as? String ?? "" }

    // MARK: Gemini

    /// Gemini files are small and a message's tokens can be updated after it is written,
    /// so the whole file is read again whenever it changes. The last record for each id wins.
    private static func readGemini(_ url: URL, into state: inout UsageFileState, cutoffDay: String) {
        guard let data = try? Data(contentsOf: url, options: .mappedIfSafe), data.count < 256 << 20 else { return }
        let antigravity = isAntigravityTranscript(url)
        let project = antigravity ? antigravityProject : "Gemini CLI"
        var records: [String: (day: String, model: String, counts: TokenCounts)] = [:]
        var model = "gemini"

        func take(_ body: [String: Any]) {
            if antigravity {
                // Antigravity reports input without the cached part.
                guard let input = body["input_tokens"] as? NSNumber, let step = body["step_index"] as? NSNumber,
                      let day = day(from: body["created_at"]) else { return }
                if let name = body["model"] as? String { model = name }
                records["\(step)"] = (day, model, TokenCounts(input: input.intValue, output: int(body["output_tokens"]),
                                                             cacheRead: int(body["cache_read_tokens"]), requests: 1))
                return
            }
            // Gemini CLI copies usageMetadata: `input` is the whole prompt including `cached`,
            // `thoughts` and `tool` are billed on top of `output` and `input`.
            guard body["type"] as? String == "gemini", let tokens = body["tokens"] as? [String: Any],
                  let id = body["id"] as? String, let day = day(from: body["timestamp"]) else { return }
            if let name = body["model"] as? String { model = name }
            let cached = int(tokens["cached"])
            let counts = TokenCounts(input: max(0, int(tokens["input"]) - cached) + int(tokens["tool"]),
                                     output: int(tokens["output"]) + int(tokens["thoughts"]),
                                     cacheRead: cached, requests: 1)
            records[id] = (day, model, counts)
        }

        if url.pathExtension == "json" {
            guard let body = object(data), let messages = body["messages"] as? [[String: Any]] else { return }
            messages.forEach(take)
        } else {
            var start = data.startIndex
            while start < data.endIndex {
                let end = data[start...].firstIndex(of: newline) ?? data.endIndex
                if end > start, let body = object(data[start..<end]) { take(body) }
                start = end < data.endIndex ? data.index(after: end) : end
            }
        }
        for record in records.values where record.day >= cutoffDay && record.counts.total > 0 {
            let bucket = UsageBucketKey(day: record.day, model: Pricing.normalize(record.model), cwd: project)
            state.buckets[bucket.encoded, default: TokenCounts()] += record.counts
        }
        state.offset = UInt64(data.count)
    }
}

// MARK: - Summaries for the panel

enum UsageRange: String, CaseIterable, Sendable {
    case today, week, month

    var days: Int {
        switch self {
        case .today: 1
        case .week: 7
        case .month: 30
        }
    }

    var title: String {
        switch self {
        case .today: L("Today")
        case .week: L("7d")
        case .month: L("30d")
        }
    }

    var heroTitle: String {
        switch self {
        case .today: L("Tokens today")
        case .week: L("Tokens, last 7 days")
        case .month: L("Tokens, last 30 days")
        }
    }
}

struct UsageTotal: Equatable, Sendable {
    var counts = TokenCounts()
    var cost = 0.0
    /// Tokens from models without a price, so the UI can say the cost is partial.
    var unpriced = 0

    mutating func add(_ row: UsageRow) {
        counts += row.counts
        if let value = row.cost { cost += value } else { unpriced += row.counts.total }
    }
}

struct UsageSummary: Equatable, Sendable {
    struct Day: Equatable, Sendable {
        let day: String
        var tokens: [Provider: Int] = [:]
        var cost = 0.0
        var total: Int { tokens.values.reduce(0, +) }
        subscript(provider: Provider) -> Int { tokens[provider] ?? 0 }
    }

    struct Group: Equatable, Sendable, Identifiable {
        let id: String
        let title: String
        var total = UsageTotal()
    }

    var range: UsageRange = .today
    var total = UsageTotal()
    var providers: [Provider: UsageTotal] = [:]
    var previous = UsageTotal()
    var days: [Day] = []
    var projects: [Group] = []
    var models: [Group] = []
    /// Tokens per session key (`provider:id`) for today.
    var sessions: [String: Int] = [:]

    static func make(rows: [UsageRow], range: UsageRange, now: Date = .now, calendar: Calendar = .current) -> Self {
        let today = calendar.startOfDay(for: now)
        func day(_ offset: Int) -> String {
            UsageScanner.dayString(calendar.date(byAdding: .day, value: offset, to: today) ?? today, calendar: calendar)
        }
        let first = day(1 - range.days)
        let previousFirst = day(1 - 2 * range.days)
        let todayKey = day(0)
        let chartDays = max(range.days, 7)
        let chartFirst = day(1 - chartDays)

        var summary = Self(range: range)
        summary.days = (0..<chartDays).map { Day(day: day($0 - chartDays + 1)) }
        let dayIndex = Dictionary(uniqueKeysWithValues: summary.days.enumerated().map { ($1.day, $0) })
        var projects: [String: Group] = [:]
        var models: [String: Group] = [:]

        for row in rows {
            if row.day >= chartFirst, let index = dayIndex[row.day] {
                summary.days[index].tokens[row.provider, default: 0] += row.counts.total
                summary.days[index].cost += row.cost ?? 0
            }
            if row.day == todayKey {
                summary.sessions["\(row.provider.rawValue):\(row.session)", default: 0] += row.counts.total
            }
            if row.day >= previousFirst && row.day < first { summary.previous.add(row) }
            guard row.day >= first else { continue }
            summary.total.add(row)
            summary.providers[row.provider, default: UsageTotal()].add(row)
            projects[row.cwd, default: Group(id: row.cwd, title: row.project)].total.add(row)
            models[row.model, default: Group(id: row.model, title: row.model)].total.add(row)
        }
        summary.projects = projects.values.sorted { $0.total.counts.total > $1.total.counts.total }
        summary.models = models.values.sorted { $0.total.counts.total > $1.total.counts.total }
        return summary
    }
}

/// Keeps the index in memory between scans and runs scans off the main actor.
actor UsageStore {
    private var index: UsageIndex?
    private var lastSave = Date.distantPast
    private var unsaved = false

    func refresh(now: Date = .now) -> [UsageRow] {
        var current = index ?? UsageIndex.load()
        if UsageScanner.update(&current, now: now) { unsaved = true }
        index = current
        // The active session changes every scan; writing the whole index each time is wasteful.
        if unsaved && now.timeIntervalSince(lastSave) >= 120 {
            try? current.save()
            lastSave = now
            unsaved = false
        }
        return UsageScanner.rows(from: current, pricing: .load(), workspaces: UsageScanner.antigravityWorkspaces())
    }
}
