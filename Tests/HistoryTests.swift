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
        print("PASS: concurrent same-project turns, separate completions, deduplication, interruption")
    }
}
