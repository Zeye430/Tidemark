import AppKit
import ServiceManagement
import SwiftUI
import UserNotifications

@MainActor
final class Dashboard: ObservableObject {
    @Published private(set) var sessions: [Session] = []
    @Published private(set) var quotas: [Provider: Quota] = [:]
    @Published private(set) var codexError: String?
    @Published private(set) var claudeError: String?
    @Published private(set) var refreshing = false
    @Published private(set) var refreshingClaude = false
    @Published private(set) var refreshingAntigravity = false
    @Published private(set) var antigravityError: String?
    /// Antigravity's Claude and GPT models group; its Gemini group is `quotas[.gemini]`.
    @Published private(set) var antigravityThirdParty: Quota?
    @Published private(set) var antigravityInstalled = false
    @Published private(set) var now = Date.now
    @Published var feedback: String?
    @Published var notifications = false {
        didSet {
            if !demo { UserDefaults.standard.set(notifications, forKey: "notify") }
        }
    }

    @Published var sound: CompletionSound = .glass {
        didSet { if !demo { UserDefaults.standard.set(sound.rawValue, forKey: "completionSoundName") } }
    }
    @Published var language: Language = .system {
        didSet {
            Localization.language = language
            if !demo { UserDefaults.standard.set(language.rawValue, forKey: "language") }
        }
    }

    @Published private(set) var usage = UsageSummary()
    @Published private(set) var usageReady = false
    @Published private(set) var scanningUsage = false
    @Published var usageRange: UsageRange = .today {
        didSet { if usageRange != oldValue { summarizeUsage() } }
    }
    @Published private(set) var launchAtLogin = false
    /// Measured height of the panel content, so the popover fits it up to the screen height.
    @Published var panelHeight: CGFloat = 720
    @Published var appearance: Appearance = .system {
        didSet { if !demo { UserDefaults.standard.set(appearance.rawValue, forKey: "appearance") } }
    }

    let demo: Bool
    @Published private(set) var claudeEventsReceived = false
    private var history = SessionHistory()
    private var seen: [URL: Date] = [:]
    private var usageRows: [UsageRow] = []
    private let usageStore = UsageStore()
    private var lastUsageScan = Date.distantPast
    private var timer: Timer?
    private var lastQuotaAttempt = Date.distantPast
    private var lastClaudeAttempt = Date.distantPast
    private var lastAntigravityAttempt = Date.distantPast
    private var claudeProbe: Quota?
    private var noticeDelegate: NoticeDelegate?

    init(demo: Bool) {
        self.demo = demo
        if demo {
            makeDemo()
        } else {
            let defaults = UserDefaults.standard
            notifications = defaults.bool(forKey: "notify")
            appearance = defaults.string(forKey: "appearance").flatMap(Appearance.init(rawValue:)) ?? .system
            language = defaults.string(forKey: "language").flatMap(Language.init(rawValue:)) ?? .system
            Localization.language = language // Observers do not run during init.
            if let name = defaults.string(forKey: "completionSoundName"), let saved = CompletionSound(rawValue: name) {
                sound = saved
            } else if defaults.object(forKey: "completionSound") != nil, !defaults.bool(forKey: "completionSound") {
                sound = .off
            }
        }
    }

    func start() {
        guard !demo, timer == nil else { return }
        let delegate = NoticeDelegate()
        delegate.openSession = { [weak self] key in
            guard let self, let session = self.sessions.first(where: { $0.id == key }) else { return }
            self.open(session)
        }
        noticeDelegate = delegate
        UNUserNotificationCenter.current().delegate = delegate
        configureLoginItem()
        Hook.prune()
        readEvents(notify: false)
        refresh()
        scanUsage()
        timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    func refresh(manual: Bool = false) {
        guard !demo else { return }
        readClaudeQuota()
        refreshClaude(manual: manual)
        refreshAntigravity(manual: manual)
        guard !refreshing else { return }
        lastQuotaAttempt = .now
        refreshing = true
        Task {
            let result = await Task.detached(priority: .utility) { Result { try CodexQuota.fetch() } }.value
            switch result {
            case .success(let quota):
                quotas[.codex] = quota
                codexError = nil
            case .failure(let error):
                codexError = error.localizedDescription
            }
            refreshing = false
        }
    }

    private func refreshClaude(manual: Bool) {
        guard !refreshingClaude, manual || claudeEventsReceived || quotas[.claude] != nil,
              now.timeIntervalSince(lastClaudeAttempt) >= (manual ? 30 : 300) else { return }
        if !manual, let quota = quotas[.claude],
           now.timeIntervalSince(quota.observedAt) < 300,
           quota.fiveHour?.isCurrent(at: now) == true,
           quota.week?.isCurrent(at: now) == true { return }

        lastClaudeAttempt = .now
        refreshingClaude = true
        Task {
            let result = await Task.detached(priority: .utility) { Result { try ClaudeQuota.fetch() } }.value
            switch result {
            case .success(let reading):
                // A slow first /usage screen can show only one window. Keep the other from the last reading.
                let file = Storage.quotas.appending(path: "claude-usage.json")
                let quota = reading.filling(from: Storage.read(Quota.self, at: file), now: .now)
                if reading.fiveHour == nil || reading.week == nil {
                    lastClaudeAttempt = Date.now.addingTimeInterval(-240)
                }
                claudeProbe = quota
                try? Storage.put(quota, in: Storage.quotas, name: "claude-usage.json")
                claudeError = nil
                readClaudeQuota()
            case .failure(let error):
                claudeError = error.localizedDescription
            }
            refreshingClaude = false
        }
    }

    /// Quota card rows: the hook clients, plus Antigravity once agy is installed.
    var quotaProviders: [Provider] {
        Provider.monitored + (antigravityInstalled || quotas[.gemini] != nil ? [.gemini] : [])
    }

    var refreshingAnyQuota: Bool { refreshing || refreshingClaude || refreshingAntigravity }

    private func refreshAntigravity(manual: Bool) {
        antigravityInstalled = AntigravityQuota.binary != nil
        guard antigravityInstalled, !refreshingAntigravity,
              now.timeIntervalSince(lastAntigravityAttempt) >= (manual ? 15 : 300) else { return }
        lastAntigravityAttempt = .now
        refreshingAntigravity = true
        Task {
            let result = await Task.detached(priority: .utility) { Result { try AntigravityQuota.fetch() } }.value
            switch result {
            case .success(let reading):
                quotas[.gemini] = reading.gemini
                // An untouched group has both windows at zero; it only takes room in the panel.
                let used = [reading.thirdParty?.fiveHour, reading.thirdParty?.week].contains { ($0?.used ?? 0) > 0 }
                antigravityThirdParty = used ? reading.thirdParty : nil
                antigravityError = nil
            case .failure(let error):
                antigravityError = error.localizedDescription
            }
            refreshingAntigravity = false
        }
    }

    private func tick() {
        now = .now
        let changed = readEvents(notify: true)
        readClaudeQuota()
        let lastAge = now.timeIntervalSince(lastQuotaAttempt)
        if lastAge >= 300 || (changed && lastAge >= 60) { refresh() }
        let usageAge = now.timeIntervalSince(lastUsageScan)
        if usageAge >= 30 || (changed && usageAge >= 5) { scanUsage() }
    }

    func scanUsage() {
        guard !demo, !scanningUsage else { return }
        scanningUsage = true
        lastUsageScan = .now
        Task {
            let rows = await usageStore.refresh()
            if rows != usageRows {
                usageRows = rows
                summarizeUsage()
            }
            usageReady = true
            scanningUsage = false
        }
    }

    private func summarizeUsage() {
        let next = UsageSummary.make(rows: usageRows, range: usageRange)
        if next != usage { usage = next }
    }

    var attentionCount: Int { sessions.filter { $0.event.phase == .approval || $0.event.phase == .failed }.count }

    func openDataFolder() {
        try? FileManager.default.createDirectory(at: Storage.directory, withIntermediateDirectories: true)
        NSWorkspace.shared.open(Storage.directory)
    }

    /// Tokens the session used today, from transcripts.
    func tokens(for session: Session) -> Int? {
        usage.sessions[session.id]
    }

    private func configureLoginItem() {
        let service = SMAppService.mainApp
        // Register once on first launch from an app bundle; after that the user's choice stands.
        if !UserDefaults.standard.bool(forKey: "loginItemConfigured"),
           Bundle.main.bundleURL.pathExtension == "app" {
            UserDefaults.standard.set(true, forKey: "loginItemConfigured")
            try? service.register()
        }
        launchAtLogin = service.status == .enabled
    }

    func toggleLaunchAtLogin() {
        guard !demo else {
            launchAtLogin.toggle()
            return
        }
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled { try service.unregister() } else { try service.register() }
        } catch {
            feedback = L("Couldn’t change login item: %@", error.localizedDescription)
        }
        launchAtLogin = service.status == .enabled
        if service.status == .requiresApproval {
            feedback = L("Allow %@ in System Settings → General → Login Items", AppInfo.name)
            SMAppService.openSystemSettingsLoginItems()
        } else {
            feedback = launchAtLogin ? L("Will open at login") : L("Won’t open at login")
        }
    }

    @discardableResult
    private func readEvents(notify: Bool) -> Bool {
        let cutoff = now.addingTimeInterval(-86_400)
        let files = Storage.files(at: Storage.events)
        var fresh: [SessionEvent] = []
        var stillPresent: [URL: Date] = [:]
        // Tool events overwrite one file per session, so a file is new again when its date changes.
        for file in files {
            let modified = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?
                .contentModificationDate ?? .distantPast
            if seen[file] == modified {
                stillPresent[file] = modified
                continue
            }
            if modified < cutoff {
                try? FileManager.default.removeItem(at: file)
                continue
            }
            if let event = Storage.read(SessionEvent.self, at: file), event.at >= cutoff {
                fresh.append(event)
            }
            stillPresent[file] = modified
        }
        seen = stillPresent
        var changed = false
        for event in fresh.sorted(by: { $0.at < $1.at }) {
            if event.provider == .claude && !claudeEventsReceived { claudeEventsReceived = true }
            let show = history.apply(event)
            changed = changed || show
            if show && notify && now.timeIntervalSince(event.at) < 60 {
                let finished = event.endsTurn
                if finished { sound.play() }
                if notifications { post(event, finished: finished) }
            }
        }
        let current = history.sessions.values.filter { $0.event.phase != .closed && $0.event.at >= cutoff }
            .sorted {
                if $0.event.phase.priority != $1.event.phase.priority {
                    return $0.event.phase.priority < $1.event.phase.priority
                }
                return $0.event.at > $1.event.at
            }
        if sessions.map(\.event) != current.map(\.event) { sessions = current }
        history.prune(before: cutoff)
        return changed
    }

    private func readClaudeQuota() {
        var samples = Storage.files(at: Storage.quotas).compactMap { file -> Quota? in
            guard let quota = Storage.read(Quota.self, at: file) else { return nil }
            if now.timeIntervalSince(quota.observedAt) > 7 * 86_400 {
                try? FileManager.default.removeItem(at: file)
                return nil
            }
            return quota
        }
        if let claudeProbe, now.timeIntervalSince(claudeProbe.observedAt) <= 7 * 86_400,
           !samples.contains(claudeProbe) { samples.append(claudeProbe) }
        // Status-line redraws can replay a lower usage value from a different session.
        let sorted = samples.sorted { $0.observedAt > $1.observedAt }
        guard let newest = sorted.first else {
            quotas[.claude] = nil
            return
        }
        func currentWindow(_ keyPath: KeyPath<Quota, QuotaWindow?>) -> QuotaWindow? {
            let windows = sorted.compactMap { $0[keyPath: keyPath] }
            guard let latest = windows.first else { return nil }
            return windows.filter { $0.resetsAt == latest.resetsAt }.max { $0.used < $1.used }
        }
        let merged = Quota(observedAt: newest.observedAt, fiveHour: currentWindow(\.fiveHour),
                           week: currentWindow(\.week))
        if quotas[.claude] != merged { quotas[.claude] = merged }
        if newest.observedAt >= lastClaudeAttempt { claudeError = nil }
    }

    func choose(_ sound: CompletionSound) {
        self.sound = sound
        sound.play()
        feedback = sound == .off ? L("Sound off") : L("Sound: %@", sound.title)
    }

    func toggleNotifications() {
        guard !demo else {
            feedback = L("Demo notification setting")
            notifications.toggle()
            return
        }
        if notifications {
            notifications = false
            feedback = L("Notifications off")
            return
        }
        Task {
            let granted = (try? await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound])) ?? false
            notifications = granted
            feedback = granted ? L("Notifications on") : L("Allow %@ in System Settings → Notifications", AppInfo.name)
        }
    }

    private func post(_ event: SessionEvent, finished: Bool) {
        let provider = event.provider, id = event.id
        Task {
            let title = await Task.detached(priority: .utility) { SessionTitle.find(provider: provider, id: id) }.value
            deliver(event, finished: finished, conversation: title)
        }
    }

    private func deliver(_ event: SessionEvent, finished: Bool, conversation: String?) {
        let content = UNMutableNotificationContent()
        content.title = "\(event.provider.title) · \(finished ? Phase.ready.title : event.title)"
        let project = event.cwd.isEmpty ? event.provider.title : URL(fileURLWithPath: event.cwd).lastPathComponent
        content.body = [project, conversation].compactMap { $0 }.joined(separator: " · ")
        content.sound = nil
        content.userInfo = ["session": event.key]
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request) { [weak self] error in
            guard error != nil else { return }
            Task { @MainActor in self?.feedback = L("Couldn’t send notification; check permissions") }
        }
    }

    func open(_ session: Session) {
        guard !demo else {
            feedback = L("Demo session · %@", session.project)
            return
        }
        if session.event.provider == .codex, let id = UUID(uuidString: session.event.id),
           let url = URL(string: "codex://threads/\(id.uuidString.lowercased())"),
           NSWorkspace.shared.open(url) { return }
        copyResume(session)
    }

    func copyResume(_ session: Session) {
        guard !demo else {
            feedback = L("Demo session · %@", session.project)
            return
        }
        guard let id = UUID(uuidString: session.event.id) else {
            feedback = L("Couldn’t build the resume command")
            return
        }
        let program = session.event.provider == .codex ? "codex resume" : "claude --resume"
        let path = session.event.cwd.replacingOccurrences(of: "'", with: "'\\''")
        let changeDirectory = path.isEmpty ? "" : "cd '\(path)' && "
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(changeDirectory + "\(program) \(id.uuidString.lowercased())", forType: .string)
        feedback = L("Resume command copied")
    }

    private func makeDemo() {
        let samples: [(Provider, String, String, Phase, TimeInterval)] = [
            (.claude, "demo-0", "payments-api", .approval, 43),
            (.codex, "demo-codex", "desktop-sync", .ready, 122),
            (.claude, "demo-1", "docs-site", .ready, 286),
            (.codex, "demo-codex-2", "checkout-web", .working, 395),
            (.claude, "demo-2", "billing-worker", .background, 519)
        ]
        sessions = samples.map { provider, id, project, phase, age in
            let event = SessionEvent(provider: provider, id: id,
                                     cwd: "/Projects/" + project,
                                     event: "", turn: nil, phase: phase, at: now.addingTimeInterval(-age))
            return Session(event: event)
        }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let daily: [(Int, Int, Int)] = [(-6, 7_300_000, 0), (-3, 29_500_000, 320_000), (-2, 900_000, 1_800_000),
                                        (-1, 4_300_000, 640_000), (0, 5_020_000, 0)]
        let projects = ["payments-api", "docs-site", "billing-worker"]
        usageRows = daily.flatMap { offset, claude, codex -> [UsageRow] in
            let day = UsageScanner.dayString(calendar.date(byAdding: .day, value: offset, to: today) ?? today)
            let claudeRows = projects.enumerated().map { index, project in
                let share = [0.5, 0.33, 0.17][index]
                let total = Double(claude) * share
                let counts = TokenCounts(input: 30, output: Int(total * 0.01), cacheWrite1h: Int(total * 0.07),
                                         cacheRead: Int(total * 0.92), requests: 12)
                return UsageRow(provider: .claude, session: "demo-\(index)", day: day, model: "claude-opus-5-5",
                                cwd: "/Projects/" + project, counts: counts,
                                cost: Pricing.builtIn["claude-opus-5-5"]?.cost(counts))
            }
            let codexCounts = TokenCounts(input: codex / 20, output: codex / 50, cacheRead: codex - codex / 20 - codex / 50,
                                          requests: 8)
            let codexRow = UsageRow(provider: .codex, session: "demo-codex", day: day, model: "gpt-6.1-sol",
                                    cwd: "/Projects/desktop-sync", counts: codexCounts, cost: nil)
            return codex > 0 ? claudeRows + [codexRow] : claudeRows
        }
        for (offset, total) in [(-2, 2_400_000), (0, 860_000)] {
            let day = UsageScanner.dayString(calendar.date(byAdding: .day, value: offset, to: today) ?? today)
            let counts = TokenCounts(input: total / 25, output: total / 100, cacheRead: total - total / 25 - total / 100, requests: 6)
            usageRows.append(UsageRow(provider: .gemini, session: "demo-gemini", day: day, model: "gemini-4-carbon",
                                      cwd: "Antigravity", counts: counts, cost: Pricing.builtIn["gemini-4-carbon"]?.cost(counts)))
        }
        usage = UsageSummary.make(rows: usageRows, range: usageRange)
        usageReady = true
        quotas = [
            .codex: Quota(observedAt: now.addingTimeInterval(-48),
                          fiveHour: QuotaWindow(used: 28, resetsAt: now.addingTimeInterval(8_160).timeIntervalSince1970),
                          week: QuotaWindow(used: 46, resetsAt: now.addingTimeInterval(181_320).timeIntervalSince1970)),
            .claude: Quota(observedAt: now.addingTimeInterval(-115),
                           fiveHour: QuotaWindow(used: 83, resetsAt: now.addingTimeInterval(5_580).timeIntervalSince1970),
                           week: QuotaWindow(used: 62, resetsAt: now.addingTimeInterval(260_760).timeIntervalSince1970)),
            .gemini: Quota(observedAt: now.addingTimeInterval(-70),
                           fiveHour: QuotaWindow(used: 12, resetsAt: now.addingTimeInterval(6_600).timeIntervalSince1970),
                           week: QuotaWindow(used: 73, resetsAt: now.addingTimeInterval(424_000).timeIntervalSince1970))
        ]
        antigravityInstalled = true
        antigravityThirdParty = Quota(observedAt: now.addingTimeInterval(-70),
                                      fiveHour: QuotaWindow(used: 35, resetsAt: now.addingTimeInterval(9_000).timeIntervalSince1970),
                                      week: QuotaWindow(used: 8, resetsAt: now.addingTimeInterval(500_000).timeIntervalSince1970))
    }
}

private final class NoticeDelegate: NSObject, UNUserNotificationCenterDelegate {
    var openSession: (@MainActor (String) -> Void)?

    func userNotificationCenter(_ center: UNUserNotificationCenter,
        willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list]
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse) async {
        guard let key = response.notification.request.content.userInfo["session"] as? String else { return }
        await openSession?(key)
    }
}

/// Completion sounds from /System/Library/Sounds.
enum CompletionSound: String, CaseIterable {
    case off, glass = "Glass", ping = "Ping", pop = "Pop", hero = "Hero", submarine = "Submarine"

    var title: String {
        switch self {
        case .off: L("Off")
        case .glass: L("Glass")
        case .ping: L("Ping")
        case .pop: L("Pop")
        case .hero: L("Hero")
        case .submarine: L("Submarine")
        }
    }

    @MainActor func play() {
        guard self != .off, let sound = NSSound(named: NSSound.Name(rawValue)) else { return }
        sound.stop()
        sound.play()
    }
}
