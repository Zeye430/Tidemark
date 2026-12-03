import Foundation

enum Provider: String, Codable, CaseIterable, Sendable {
    case codex, claude, gemini

    var title: String {
        switch self {
        case .codex: "Codex"
        case .claude: "Claude Code"
        case .gemini: "Antigravity"
        }
    }

    /// Clients that report sessions through hooks. Antigravity joins the quota card separately.
    static let monitored: [Provider] = [.claude, .codex]
}

enum Phase: String, Codable {
    case idle, working, background, approval, ready, failed, interrupted, closed

    var title: String {
        switch self {
        case .idle: L("Idle")
        case .working: L("Working")
        case .background: L("Running in background")
        case .approval: L("Needs approval")
        case .ready: L("Reply ready")
        case .failed: L("Failed")
        case .interrupted: L("Interrupted")
        case .closed: L("Closed")
        }
    }

    var priority: Int {
        switch self {
        case .approval, .failed: 0
        case .ready: 1
        case .working, .background: 2
        default: 3
        }
    }
}

enum SessionFailure: String, Codable {
    case rateLimit = "rate_limit"
    case authentication = "authentication_failed"

    var title: String {
        switch self {
        case .rateLimit: L("Usage limit reached")
        case .authentication: L("Sign-in failed")
        }
    }
}

struct SessionEvent: Codable, Equatable {
    let provider: Provider
    let id: String
    let cwd: String
    let event: String
    let turn: String?
    let phase: Phase
    let at: Date
    var failure: SessionFailure? = nil

    var key: String { "\(provider.rawValue):\(id)" }
    var title: String { failure?.title ?? phase.title }
    var endsTurn: Bool { event == "Stop" && (phase == .ready || phase == .background) }

    static func read(_ payload: [String: Any], provider: Provider, at: Date = .now) -> Self? {
        guard let id = payload["session_id"] as? String, !id.isEmpty,
              let event = payload["hook_event_name"] as? String else { return nil }
        if provider == .codex, let transcript = payload["transcript_path"] as? String,
           transcript.contains("/subagents/") { return nil }

        let phase: Phase
        switch event {
        case "SessionStart":
            if payload["source"] as? String == "compact" { return nil }
            phase = .idle
        case "UserPromptSubmit", "PreToolUse", "PostToolUse": phase = .working
        case "PermissionRequest": phase = .approval
        case "Stop":
            let tasks = payload["background_tasks"] as? [[String: Any]] ?? []
            let background = tasks.contains {
                let status = $0["status"] as? String
                return status == nil || status == "running" || status == "pending"
            }
            phase = background ? .background : .ready
        case "StopFailure": phase = .failed
        case "Interrupt": phase = .interrupted
        case "SessionEnd": phase = .closed
        default: return nil
        }
        let failure = phase == .failed
            ? (payload["error"] as? String).flatMap(SessionFailure.init(rawValue:))
            : nil
        return Self(provider: provider, id: id, cwd: payload["cwd"] as? String ?? "",
                    event: event, turn: payload["turn_id"] as? String, phase: phase,
                    at: at, failure: failure)
    }
}

struct Session: Identifiable {
    var id: String { event.key }
    var event: SessionEvent
    var completedTurn: String?
    var project: String {
        let name = URL(fileURLWithPath: event.cwd).lastPathComponent
        return event.cwd.isEmpty || name.isEmpty ? event.provider.title : name
    }
}

struct SessionHistory {
    private(set) var sessions: [String: Session] = [:]

    mutating func prune(before cutoff: Date) {
        sessions = sessions.filter { $0.value.event.at >= cutoff }
    }

    mutating func apply(_ event: SessionEvent) -> Bool {
        let previous = sessions[event.key]
        if let previous, previous.event.at > event.at { return false }
        // A session can exit immediately after emitting Stop. Keep its result visible.
        if event.phase == .closed, let previous, [.ready, .failed].contains(previous.event.phase) {
            return false
        }
        // A turn has ended even when background tasks are still running.
        if event.endsTurn, let previous,
           (event.turn != nil && event.turn == previous.completedTurn) ||
            (event.turn == nil && previous.event.endsTurn) { return false }
        let completedTurn = event.endsTurn ? event.turn : previous?.completedTurn
        sessions[event.key] = Session(event: event, completedTurn: completedTurn)
        return event.endsTurn || (event.phase == .failed && previous?.event.phase != .failed)
    }
}

struct QuotaWindow: Codable, Equatable, Sendable {
    let used: Double
    let resetsAt: Date?

    init?(used: Double?, resetsAt: Double?) {
        guard let used, used.isFinite, (0...100).contains(used),
              resetsAt?.isFinite != false else { return nil }
        self.used = used
        self.resetsAt = resetsAt.map(Date.init(timeIntervalSince1970:))
    }

    func isCurrent(at now: Date) -> Bool { resetsAt.map { $0 > now } ?? true }
}

struct Quota: Codable, Equatable, Sendable {
    let observedAt: Date
    let fiveHour: QuotaWindow?
    let week: QuotaWindow?

    static func claude(_ payload: [String: Any], now: Date = .now) -> Self? {
        guard let limits = payload["rate_limits"] as? [String: Any] else { return nil }
        func window(_ key: String) -> QuotaWindow? {
            guard let value = limits[key] as? [String: Any] else { return nil }
            return QuotaWindow(used: value["used_percentage"] as? Double, resetsAt: value["resets_at"] as? Double)
        }
        return make(now, window("five_hour"), window("seven_day"))
    }

    static func codex(_ payload: [String: Any], now: Date = .now) -> Self? {
        let byID = payload["rateLimitsByLimitId"] as? [String: [String: Any]]
        guard let limits = byID?["codex"] ?? payload["rateLimits"] as? [String: Any] else { return nil }
        func window(_ minutes: Int) -> QuotaWindow? {
            [limits["primary"], limits["secondary"]].compactMap { $0 as? [String: Any] }
                .first { $0["windowDurationMins"] as? Int == minutes }
                .flatMap { QuotaWindow(used: $0["usedPercent"] as? Double, resetsAt: $0["resetsAt"] as? Double) }
        }
        return make(now, window(300), window(10_080))
    }

    /// Fills a window this reading lacks with the older reading's, if that one has not reset yet.
    func filling(from older: Quota?, now: Date) -> Quota {
        guard let older else { return self }
        func keep(_ window: QuotaWindow?) -> QuotaWindow? { window?.isCurrent(at: now) == true ? window : nil }
        return Quota(observedAt: observedAt, fiveHour: fiveHour ?? keep(older.fiveHour), week: week ?? keep(older.week))
    }

    private static func make(_ now: Date, _ fiveHour: QuotaWindow?, _ week: QuotaWindow?) -> Self? {
        guard fiveHour != nil || week != nil else { return nil }
        return Self(observedAt: now, fiveHour: fiveHour, week: week)
    }
}

enum Storage {
    static var directory: URL {
        let root = ProcessInfo.processInfo.environment["TIDEMARK_DATA_DIR"].map { URL(fileURLWithPath: $0) }
        return root ?? URL.applicationSupportDirectory.appending(path: "Tidemark", directoryHint: .isDirectory)
    }

    static var events: URL { directory.appending(path: "events", directoryHint: .isDirectory) }
    static var quotas: URL { directory.appending(path: "quota", directoryHint: .isDirectory) }

    static func put<T: Encodable>(_ item: T, in directory: URL, name: String) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        try JSONEncoder().encode(item).write(to: directory.appending(path: name), options: .atomic)
    }

    static func files(at directory: URL) -> [URL] {
        let items = try? FileManager.default.contentsOfDirectory(at: directory,
            includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles])
        return (items ?? []).filter { $0.pathExtension == "json" }
    }

    static func read<T: Decodable>(_ type: T.Type, at url: URL) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
}

enum Appearance: String, CaseIterable {
    case system, light, dark

    var title: String {
        switch self {
        case .system: L("System")
        case .light: L("Light")
        case .dark: L("Dark")
        }
    }
}
