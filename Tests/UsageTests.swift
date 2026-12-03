import Foundation

// Token scanning, pricing, quota parsing and pruning against fixture files in a scratch folder.
// Run with scripts/test.sh, which compiles this file together with the app sources it needs.
@main struct Check {
    static func write(_ url: URL, _ lines: [[String: Any]], append: Bool = false) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let text = try lines.map { String(decoding: try JSONSerialization.data(withJSONObject: $0), as: UTF8.self) + "\n" }
            .joined()
        if append, let handle = try? FileHandle(forWritingTo: url) {
            try handle.seekToEnd()
            try handle.write(contentsOf: Data(text.utf8))
            try handle.close()
        } else {
            try Data(text.utf8).write(to: url)
        }
    }

    static func assistant(_ id: String, _ request: String, at: String, model: String = "claude-opus-5-5",
                          input: Int = 10, output: Int = 100, write: Int = 0, hour: Int = 0, read: Int = 0) -> [String: Any] {
        ["type": "assistant", "timestamp": at, "cwd": "/work/alpha", "requestId": request,
         "message": ["id": id, "model": model, "usage": [
             "input_tokens": input, "output_tokens": output, "cache_creation_input_tokens": write,
             "cache_read_input_tokens": read, "cache_creation": ["ephemeral_1h_input_tokens": hour]]]]
    }

    static func main() throws {
        let root = URL(fileURLWithPath: CommandLine.arguments[1])
        setenv("CLAUDE_CONFIG_DIR", root.appending(path: "claude").path, 1)
        setenv("CODEX_HOME", root.appending(path: "codex").path, 1)
        setenv("TIDEMARK_DATA_DIR", root.appending(path: "data").path, 1)
        setenv("GEMINI_HOME", root.appending(path: "gemini").path, 1)

        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let now = Date.now
        let stamp = formatter.string(from: now)
        let yesterday = formatter.string(from: now.addingTimeInterval(-86_400))
        let ancient = formatter.string(from: now.addingTimeInterval(-90 * 86_400))
        let today = UsageScanner.dayString(now)

        // Claude: one message split over three lines, one subagent file, one line past retention.
        let session = root.appending(path: "claude/projects/-work-alpha/11111111-1111-1111-1111-111111111111.jsonl")
        let line = assistant("msg_1", "req_1", at: stamp, write: 1000, hour: 400, read: 5000)
        try write(session, [line, ["type": "user", "timestamp": stamp], line, line,
                            assistant("msg_old", "req_old", at: ancient),
                            assistant("msg_y", "req_y", at: yesterday, model: "claude-opus-5-5[1m]", output: 50)])
        let agent = root.appending(path: "claude/projects/-work-alpha/11111111-1111-1111-1111-111111111111/subagents/agent-a1.jsonl")
        try write(agent, [assistant("msg_2", "req_2", at: stamp, model: "claude-haiku-5-5", input: 1, output: 9)])

        // Codex: a rollout with per-response records, and an older one with only cumulative totals.
        let rollout = root.appending(path: "codex/sessions/2026/12/03/rollout-2026-12-03T10-00-00-01a0d645-ff87-7ae2-bec3-b19d363ec30a.jsonl")
        let record: (String, Int) -> [String: Any] = { id, input in
            ["timestamp": stamp, "type": "token_usage_record", "payload": [
                "turn_id": "t1", "response_id": id,
                "usage": ["input_tokens": input, "cached_input_tokens": 600, "cache_write_input_tokens": 0,
                          "output_tokens": 40, "total_tokens": input + 40]]]
        }
        try write(rollout, [
            ["timestamp": stamp, "type": "session_meta", "payload": ["cwd": "/work/beta"]],
            ["timestamp": stamp, "type": "turn_context", "payload": ["turn_id": "t1", "model": "gpt-6.1-sol", "cwd": "/work/beta"]],
            record("resp_1", 1000), record("resp_1", 1000),
            ["timestamp": stamp, "type": "event_msg", "payload": ["type": "token_count", "info": [
                "total_token_usage": ["input_tokens": 1000, "cached_input_tokens": 600, "output_tokens": 40]]]],
        ])
        let legacy = root.appending(path: "codex/sessions/2026/12/02/rollout-2026-12-02T10-00-00-01a0d645-0000-7ae2-bec3-b19d363ec30a.jsonl")
        let total: (Int, Int) -> [String: Any] = { input, output in
            ["timestamp": stamp, "type": "event_msg", "payload": ["type": "token_count", "info": [
                "total_token_usage": ["input_tokens": input, "cached_input_tokens": input / 2, "output_tokens": output]]]]
        }
        try write(legacy, [total(200, 20), total(200, 20), total(500, 50)])

        // Gemini: an Antigravity transcript in a hidden folder, repeated under a second install,
        // and Gemini CLI sessions in both file formats with a message whose tokens were rewritten.
        let step: (Int, Int, Int, Int) -> [String: Any] = { index, input, output, cached in
            ["step_index": index, "type": "PLANNER_RESPONSE", "created_at": stamp, "model": "gemini-4-carbon-high",
             "input_tokens": input, "output_tokens": output, "cache_read_tokens": cached]
        }
        let brain = "conv-1/.system_generated/logs/transcript_full.jsonl"
        try write(root.appending(path: "gemini/antigravity/brain/" + brain),
                  [["step_index": 0, "type": "USER_INPUT", "created_at": stamp, "content": "hi"],
                   step(1, 100, 10, 1000), step(2, 50, 5, 2000)])
        try write(root.appending(path: "gemini/antigravity-ide/brain/" + brain), [step(1, 100, 10, 1000)])
        let message: (String, Int) -> [String: Any] = { id, output in
            ["id": id, "timestamp": stamp, "type": "gemini", "model": "gemini-3.8-flash",
             "tokens": ["input": 900, "output": output, "cached": 600, "thoughts": 20, "tool": 5, "total": 0]]
        }
        try write(root.appending(path: "gemini/tmp/abc123/chats/session-2026-12-03T10-00-aaaa.jsonl"),
                  [["sessionId": "aaaa", "projectHash": "abc123"], message("m1", 10), message("m1", 30),
                   ["$set": ["lastUpdated": stamp]]])
        try JSONSerialization.data(withJSONObject: ["sessionId": "bbbb", "messages": [message("m2", 40)]])
            .write(to: root.appending(path: "gemini/tmp/abc123/chats/session-old.json"))

        var index = UsageIndex()
        precondition(UsageScanner.update(&index, now: now))
        var rows = UsageScanner.rows(from: index, pricing: .load())
        var summary = UsageSummary.make(rows: rows, range: .today, now: now)
        let claude = summary.providers[.claude]!.counts
        precondition(claude == TokenCounts(input: 11, output: 109, cacheWrite5m: 600, cacheWrite1h: 400, cacheRead: 5000, requests: 2),
                     "claude today \(claude)")
        let opus = Pricing.builtIn["claude-opus-5-5"]!
        // Typed in steps: older compilers time out inferring the one-line form.
        let opusUSD: [Double] = [10 * 4, 100 * 20, 600 * 5, 400 * 8, 5000 * 0.2]
        let otherUSD: [Double] = [1 * 0.1, 9 * 0.5]
        let expected = (opusUSD + otherUSD).reduce(0, +) / 1e6
        precondition(abs(summary.providers[.claude]!.cost - expected) < 1e-9)
        precondition(opus.cost(TokenCounts(output: 1_000_000)) == 20)
        precondition(summary.sessions["claude:11111111-1111-1111-1111-111111111111"] == 6110 + 10)

        let codex = summary.providers[.codex]!
        // 1000 from the record (600 cached) + 500 + 50 from cumulative totals (250 cached).
        precondition(codex.counts == TokenCounts(input: 400 + 250, output: 40 + 50, cacheRead: 600 + 250, requests: 3),
                     "codex today \(codex.counts)")
        precondition(codex.cost == 0 && codex.unpriced == codex.counts.total)
        precondition(summary.projects.map(\.title).sorted() == ["Antigravity", "Codex", "Gemini CLI", "alpha", "beta"],
                     "\(summary.projects.map(\.title))")
        let gemini = summary.providers[.gemini]!
        // Antigravity: 150 in, 15 out, 3000 cached (the second install's copy is ignored).
        // CLI: per message 300 uncached + 5 tool in, output + 20 thoughts, 600 cached; m1 counts once with output 30.
        precondition(gemini.counts == TokenCounts(input: 150 + 305 * 2, output: 15 + 50 + 60, cacheRead: 3000 + 1200, requests: 4),
                     "gemini today \(gemini.counts)")
        let carbon = Pricing.load().price(for: "gemini-4-carbon-high")!
        precondition(carbon.output == 20 && gemini.unpriced == 0)

        // Antigravity conversations take their project from conversation_summaries.db;
        // a later install folder is read, the backup folder is not.
        let sqlite = Process()
        sqlite.executableURL = URL(fileURLWithPath: "/usr/bin/sqlite3")
        sqlite.arguments = [root.appending(path: "gemini/antigravity/conversation_summaries.db").path,
                            "create table conversation_summaries (conversation_id text primary key, workspace_uris text not null);"
                            + "insert into conversation_summaries values ('conv-1', '[\"file:///work/gamma%20x\",\"file:///work/other\"]');"
                            + "insert into conversation_summaries values ('conv-2', '[]');"]
        try sqlite.run()
        sqlite.waitUntilExit()
        precondition(sqlite.terminationStatus == 0)
        precondition(UsageScanner.antigravityWorkspaces() == ["conv-1": "/work/gamma x"], "\(UsageScanner.antigravityWorkspaces())")
        try write(root.appending(path: "gemini/antigravity-vscode/brain/conv-2/.system_generated/logs/transcript_full.jsonl"),
                  [step(1, 7, 3, 0)])
        try write(root.appending(path: "gemini/antigravity-backup/brain/conv-3/.system_generated/logs/transcript_full.jsonl"),
                  [step(1, 1000, 1000, 0)])
        var placed = UsageIndex()
        UsageScanner.update(&placed, now: now)
        let projects = UsageSummary.make(rows: UsageScanner.rows(from: placed, pricing: .load(),
                                                                 workspaces: UsageScanner.antigravityWorkspaces()),
                                         range: .today, now: now).projects
        let gamma = projects.first { $0.title == "gamma x" }
        precondition(gamma?.total.counts == TokenCounts(input: 150, output: 15, cacheRead: 3000, requests: 2), "\(projects)")
        precondition(projects.first { $0.title == "Antigravity" }?.total.counts.total == 10, "\(projects)")
        UsageScanner.update(&index, now: now)

        let week = UsageSummary.make(rows: rows, range: .week, now: now)
        precondition(week.days.count == 7 && week.days.last?.day == today)
        precondition(week.models.contains { $0.id == "claude-opus-5-5" }, "[1m] suffix should fold into the base model")
        precondition(week.previous.counts.total == 0 && summary.previous.counts.output == 50)

        // Appending only reads the new bytes; an unchanged index reports no change.
        precondition(!UsageScanner.update(&index, now: now))
        try write(session, [assistant("msg_3", "req_3", at: stamp, output: 1)], append: true)
        precondition(UsageScanner.update(&index, now: now))
        rows = UsageScanner.rows(from: index, pricing: .load())
        summary = UsageSummary.make(rows: rows, range: .today, now: now)
        precondition(summary.providers[.claude]!.counts.output == 110)

        // A rewritten, shorter file replaces its earlier contribution.
        try write(session, [assistant("msg_9", "req_9", at: stamp, input: 1, output: 1)])
        precondition(UsageScanner.update(&index, now: now))
        summary = UsageSummary.make(rows: UsageScanner.rows(from: index, pricing: .load()), range: .today, now: now)
        precondition(summary.providers[.claude]!.counts.output == 1 + 9)

        // The index survives a save and load.
        try index.save()
        let loaded = UsageIndex.load()
        precondition(loaded.files.count == index.files.count)
        var reloaded = loaded
        precondition(!UsageScanner.update(&reloaded, now: now))

        // Pricing normalizes model ids and lets pricing.json override.
        precondition(Pricing.normalize("claude-opus-5-5[1m]") == "claude-opus-5-5")
        precondition(Pricing.normalize("claude-haiku-4-5-20251001") == "claude-haiku-4-5")
        precondition(Pricing.load().price(for: "claude-opus-4-8")?.output == 25)
        try JSONSerialization.data(withJSONObject: ["gpt-6.1-sol": [
            "input": 1, "output": 2, "cacheWrite5m": 1, "cacheWrite1h": 1, "cacheRead": 0.5]])
            .write(to: Pricing.file)
        precondition(Pricing.load().price(for: "gpt-6.1-sol")?.output == 2)

        // A partial Claude reading keeps the other window from the previous one until it resets.
        let old = Quota(observedAt: now, fiveHour: QuotaWindow(used: 10, resetsAt: now.addingTimeInterval(3600).timeIntervalSince1970),
                        week: QuotaWindow(used: 30, resetsAt: now.addingTimeInterval(86_400).timeIntervalSince1970))
        let partial = Quota(observedAt: now, fiveHour: QuotaWindow(used: 12, resetsAt: now.addingTimeInterval(3600).timeIntervalSince1970), week: nil)
        precondition(partial.filling(from: old, now: now).week?.used == 30)
        precondition(partial.filling(from: old, now: now.addingTimeInterval(2 * 86_400)).week == nil)

        // Antigravity quota from `agy usage --json`: remaining fractions become used percentages,
        // an unstarted window (epoch reset) has no reset time, and groups are told apart by bucket id.
        let agy = #"""
        {"status":"SUCCESS","command":{"name":"usage","data":{"groups":[
          {"name":"Gemini Models","buckets":[
            {"id":"gemini-weekly","window":"weekly","remaining_fraction":0.25,"reset_time":"2026-12-08T15:13:33Z"},
            {"id":"gemini-5h","window":"5h","remaining_fraction":0.875,"reset_time":"2026-12-03T19:37:43Z"}]},
          {"name":"Claude and GPT models","buckets":[
            {"id":"3p-weekly","window":"weekly","remaining_fraction":1,"reset_time":"1970-01-01T00:00:00Z"},
            {"id":"3p-5h","window":"5h","remaining_fraction":1,"reset_time":"1970-01-01T00:00:00Z"}]}]}}}
        """#
        let reading = try AntigravityQuota.parse(Data(agy.utf8), now: now)
        precondition(reading.gemini?.week?.used == 75 && reading.gemini?.fiveHour?.used == 12.5, "\(reading)")
        precondition(reading.gemini?.week?.resetsAt == ISO8601DateFormatter().date(from: "2026-12-08T15:13:33Z"))
        precondition(reading.thirdParty?.fiveHour?.used == 0 && reading.thirdParty?.fiveHour?.resetsAt == nil)
        do {
            _ = try AntigravityQuota.parse(Data(#"{"status":"ERROR","response":"not signed in"}"#.utf8))
            preconditionFailure("an error reply should throw")
        } catch is AntigravityQuota.Failure {}

        // Tool events overwrite one file per session; old files are pruned.
        let events = Storage.events
        try FileManager.default.createDirectory(at: events, withIntermediateDirectories: true)
        let stale = events.appending(path: "stale.json")
        try Data("{}".utf8).write(to: stale)
        try FileManager.default.setAttributes([.modificationDate: now.addingTimeInterval(-2 * 86_400)], ofItemAtPath: stale.path)
        Hook.prune(now: now)
        precondition(!FileManager.default.fileExists(atPath: stale.path))

        // Conversation titles for notifications.
        let titled = root.appending(path: "claude/projects/-titles")
        func user(_ content: Any, meta: Bool = false) -> [String: Any] {
            ["type": "user", "isMeta": meta, "message": ["role": "user", "content": content]]
        }
        try write(titled.appending(path: "renamed.jsonl"), [
            user("hello there friend"),
            ["type": "ai-title", "aiTitle": "Generated name"],
            ["type": "custom-title", "customTitle": "Name I chose"],
            ["type": "ai-title", "aiTitle": "Later generated name"],
        ])
        precondition(SessionTitle.find(provider: .claude, id: "renamed") == "Name I chose")
        try write(titled.appending(path: "generated.jsonl"), [
            ["type": "ai-title", "aiTitle": "First name"], ["type": "ai-title", "aiTitle": "  Fix\nnotifications  "],
        ])
        precondition(SessionTitle.find(provider: .claude, id: "generated") == "Fix notifications")
        try write(titled.appending(path: "untitled.jsonl"), [
            user("<local-command-caveat>Caveat</local-command-caveat>"),
            user("<command-name>/usage</command-name>\n<command-message>usage</command-message>"),
            user("internal note", meta: true),
            user("hi"),
            user([["type": "tool_result", "content": "output"]]),
            user([["type": "text", "text": "<ide_opened_file>The user opened a.swift</ide_opened_file>"],
                  ["type": "text", "text": "<system-reminder>x</system-reminder>Please review\n the <pasted_content id=\"1\">diff</pasted_content>"]]),
        ])
        precondition(SessionTitle.find(provider: .claude, id: "untitled") == "Please review the diff",
                     "\(SessionTitle.find(provider: .claude, id: "untitled") ?? "nil")")
        try write(titled.appending(path: "commands-only.jsonl"), [user("<command-name>/usage</command-name>")])
        precondition(SessionTitle.find(provider: .claude, id: "commands-only") == nil)
        precondition(SessionTitle.find(provider: .claude, id: "missing") == nil)
        precondition(SessionTitle.find(provider: .claude, id: "../renamed") == nil)

        // Large transcripts: only the first and last megabyte are read.
        let padding = String(repeating: "x", count: 1_000)
        let filler = (0..<3_000).map { ["type": "progress", "pad": "\($0)" + padding] as [String: Any] }
        try write(titled.appending(path: "large.jsonl"), [["type": "ai-title", "aiTitle": "Early title"]] + filler)
        precondition(SessionTitle.find(provider: .claude, id: "large") == "Early title")
        try write(titled.appending(path: "large.jsonl"), [["type": "custom-title", "customTitle": "Late rename"]], append: true)
        precondition(SessionTitle.find(provider: .claude, id: "large") == "Late rename")

        precondition(SessionTitle.clean(String(repeating: "a", count: 50))! == String(repeating: "a", count: 39) + "…")
        try write(root.appending(path: "codex/session_index.jsonl"), [
            ["id": "thread-1", "thread_name": "First idea"],
            ["id": "thread-2", "thread_name": "Other thread"],
            ["id": "thread-1", "thread_name": "Renamed thread"],
        ])
        precondition(SessionTitle.find(provider: .codex, id: "thread-1") == "Renamed thread")
        precondition(SessionTitle.find(provider: .codex, id: "thread-3") == nil)
        precondition(SessionTitle.find(provider: .gemini, id: "thread-1") == nil)

        print("PASS: dedupe, subagents, Antigravity workspaces and quota, 1h cache writes, Codex records and cumulative totals, incremental append, rewrite, pricing, partial quota, pruning, conversation titles")
    }
}
