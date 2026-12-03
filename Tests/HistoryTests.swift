import Foundation

@main struct Check {
    static func main() {
        var history = SessionHistory()
        func event(_ kind: String, _ id: String, _ turn: String, _ when: TimeInterval) -> SessionEvent {
            let fields = ["session_id": id, "turn_id": turn, "hook_event_name": kind, "cwd": "/work/same"]
            return SessionEvent.read(fields, provider: .codex, at: Date(timeIntervalSince1970: when))!
        }
        precondition(!history.apply(event("UserPromptSubmit", "A", "1", 1)))
        precondition(!history.apply(event("UserPromptSubmit", "B", "2", 2)))
        precondition(history.apply(event("Stop", "B", "2", 3)))
        precondition(history.apply(event("Stop", "A", "1", 4)))
        precondition(!history.apply(event("Stop", "A", "1", 5)))
        precondition(!history.apply(event("SessionEnd", "A", "1", 5)))
        precondition(history.sessions["codex:A"]?.event.phase == .ready)
        precondition(history.sessions["codex:B"]?.event.phase == .ready)
        precondition(!history.apply(event("UserPromptSubmit", "A", "3", 6)))
        precondition(!history.apply(event("Stop", "A", "1", 7)))
        precondition(!history.apply(event("Interrupt", "A", "3", 8)))
        precondition(history.sessions["codex:A"]?.event.phase == .interrupted)
        precondition(history.sessions.count == 2)

        // Claude sends no turn id, and may stop while background tasks are still running.
        func claude(_ kind: String, _ when: TimeInterval, tasks: [[String: Any]] = []) -> SessionEvent {
            let fields: [String: Any] = ["session_id": "C", "hook_event_name": kind, "cwd": "/work/same",
                                         "background_tasks": tasks]
            return SessionEvent.read(fields, provider: .claude, at: Date(timeIntervalSince1970: when))!
        }
        precondition(!history.apply(claude("UserPromptSubmit", 10)))
        let backgroundStop = claude("Stop", 11, tasks: [["status": "running"]])
        precondition(backgroundStop.phase == .background && backgroundStop.endsTurn)
        precondition(history.apply(backgroundStop), "a stop with background tasks still finishes the turn")
        precondition(!history.apply(claude("Stop", 12)), "the same turn is not announced twice")
        precondition(!history.apply(claude("UserPromptSubmit", 13)))
        precondition(history.apply(claude("Stop", 14)))
        print("PASS: concurrent same-project turns, separate completions, deduplication, interruption, background stops")
    }
}
