import Foundation
import Testing
@testable import IlotCore

private func t(_ s: TimeInterval) -> Date { Date(timeIntervalSince1970: s) }
private func ev(_ kind: HookEvent.Kind, _ id: String, at s: TimeInterval, cwd: String = "/dev/app",
                prompt: String? = nil, last: String? = nil, notif: String? = nil, background: Bool = false,
                agent: String? = nil, tool: String? = nil) -> HookEvent {
  HookEvent(kind: kind, sessionID: id, cwd: cwd, at: t(s), prompt: prompt, lastAssistantMessage: last,
            notificationType: notif, hasBackgroundWork: background, agentID: agent, toolName: tool)
}

@Test func `a prompt puts the session to work and a stop makes it wait`() {
  var board = SessionBoard()
  board.apply(ev(.userPromptSubmit, "a", at: 10, prompt: "Ajoute l'export"))
  #expect(board.sessions["a"]?.phase == .working(since: t(10)))
  #expect(board.sessions["a"]?.firstPrompt == "Ajoute l'export")
  board.apply(ev(.stop, "a", at: 70, last: "Export ajouté."))
  #expect(board.sessions["a"]?.phase == .waiting(.finished, since: t(70)))
  #expect(board.sessions["a"]?.lastAssistantMessage == "Export ajouté.")
}

@Test func `a stop with background work keeps the session working`() {
  var board = SessionBoard()
  board.apply(ev(.userPromptSubmit, "a", at: 10))
  board.apply(ev(.stop, "a", at: 20, background: true))
  #expect(board.sessions["a"]?.phase == .working(since: t(10)))
}

@Test func `a permission request waits and the next tool use resumes work`() {
  var board = SessionBoard()
  board.apply(ev(.userPromptSubmit, "a", at: 10))
  board.apply(ev(.permissionRequest, "a", at: 20))
  board.apply(ev(.notification, "a", at: 21, notif: "permission_prompt"))
  #expect(board.sessions["a"]?.phase == .waiting(.permission, since: t(20)))
  board.apply(ev(.postToolUse, "a", at: 30))
  #expect(board.sessions["a"]?.phase == .working(since: t(30)))
}

@Test func `tool use does not wake a finished session`() {
  var board = SessionBoard()
  board.apply(ev(.stop, "a", at: 20))
  board.apply(ev(.postToolUse, "a", at: 30))
  #expect(board.sessions["a"]?.phase == .waiting(.finished, since: t(20)))
}

@Test func `waiting sessions are ordered by urgency then by age`() {
  var board = SessionBoard()
  board.apply(ev(.stop, "done-old", at: 10))
  board.apply(ev(.stop, "done-new", at: 50))
  board.apply(ev(.permissionRequest, "perm", at: 60))
  board.apply(ev(.notification, "question", at: 40, notif: "agent_needs_input"))
  #expect(board.waiting.map(\.id) == ["perm", "question", "done-old", "done-new"])
}

@Test func `session end removes the session and prune drops stale ones`() {
  var board = SessionBoard()
  board.apply(ev(.stop, "a", at: 10))
  board.apply(ev(.stop, "b", at: 5_000))
  board.apply(ev(.sessionEnd, "a", at: 20))
  #expect(board.sessions["a"] == nil)
  board.prune(olderThan: t(1_000))
  #expect(board.sessions["b"] != nil)
  board.prune(olderThan: t(6_000))
  #expect(board.sessions.isEmpty)
}

@Test func `project name comes from the folder`() {
  var board = SessionBoard()
  board.apply(ev(.stop, "a", at: 10, cwd: "/Users/me/Projet/DELTA/market-signal"))
  #expect(board.sessions["a"]?.projectName == "market-signal")
}

@Test func `a tool use from another agent does not end a permission wait`() {
  var board = SessionBoard()
  board.apply(ev(.permissionRequest, "a", at: 10, agent: "x", tool: "Bash"))
  board.apply(ev(.postToolUse, "a", at: 12, agent: "y", tool: "Read"))
  #expect(board.sessions["a"]?.phase == .waiting(.permission, since: t(10)))
  board.apply(ev(.postToolUse, "a", at: 14, agent: "x", tool: "Bash"))
  #expect(board.sessions["a"]?.phase == .working(since: t(14)))
  #expect(board.sessions["a"]?.waitingOn == nil)
}

@Test func `a late permission prompt does not undo the resumed work`() {
  var board = SessionBoard()
  board.apply(ev(.permissionRequest, "a", at: 10, agent: "x", tool: "Bash"))
  board.apply(ev(.postToolUse, "a", at: 16.1, agent: "x", tool: "Bash"))
  board.apply(ev(.notification, "a", at: 16.0, notif: "permission_prompt"))
  #expect(board.sessions["a"]?.phase == .working(since: t(16.1)))
  #expect(board.sessions["a"]?.lastEventAt == t(16.1))
}

@Test func `an unhandled notification creates nothing`() {
  var board = SessionBoard()
  board.apply(ev(.notification, "a", at: 10, notif: "auth_success"))
  #expect(board.sessions["a"] == nil)
  board.apply(ev(.notification, "a", at: 11, notif: "elicitation_response"))
  #expect(board.sessions["a"] == nil)
}

@Test func `events after a session end are ignored until a new prompt`() {
  var board = SessionBoard()
  board.apply(ev(.stop, "a", at: 10))
  board.apply(ev(.sessionEnd, "a", at: 20))
  board.apply(ev(.postToolUse, "a", at: 21))
  #expect(board.sessions["a"] == nil)
  board.apply(ev(.userPromptSubmit, "a", at: 30, prompt: "Reprends"))
  #expect(board.sessions["a"]?.phase == .working(since: t(30)))
}

@Test func `idle prompt, questions and their answers`() {
  var board = SessionBoard()
  board.apply(ev(.userPromptSubmit, "a", at: 10))
  board.apply(ev(.notification, "a", at: 20, notif: "idle_prompt"))
  #expect(board.sessions["a"]?.phase == .waiting(.finished, since: t(20)))
  board.apply(ev(.notification, "a", at: 30, notif: "idle_prompt"))
  #expect(board.sessions["a"]?.phase == .waiting(.finished, since: t(20)))
  board.apply(ev(.notification, "b", at: 40, notif: "idle_prompt"))
  #expect(board.sessions["b"]?.phase == .waiting(.finished, since: t(40)))
  board.apply(ev(.userPromptSubmit, "c", at: 10))
  board.apply(ev(.notification, "c", at: 50, notif: "elicitation_url_dialog"))
  #expect(board.sessions["c"]?.phase == .waiting(.question, since: t(50)))
  board.apply(ev(.notification, "c", at: 60, notif: "elicitation_response"))
  #expect(board.sessions["c"]?.phase == .working(since: t(60)))
  #expect(board.sessions["c"]?.waitingOn == nil)
}

@Test func `a question wait is woken by a matching tool use`() {
  var board = SessionBoard()
  board.apply(ev(.notification, "a", at: 10, notif: "agent_needs_input", agent: "x"))
  #expect(board.sessions["a"]?.phase == .waiting(.question, since: t(10)))
  board.apply(ev(.postToolUse, "a", at: 15, agent: "y", tool: "Read"))
  #expect(board.sessions["a"]?.phase == .waiting(.question, since: t(10)))
  board.apply(ev(.postToolUse, "a", at: 20, agent: "x", tool: "Read"))
  #expect(board.sessions["a"]?.phase == .working(since: t(20)))
}

@Test func `prune keeps a session with a recent event even if its phase is old`() {
  var board = SessionBoard()
  board.apply(ev(.userPromptSubmit, "a", at: 0))
  board.apply(ev(.postToolUse, "a", at: 9 * 3600))
  board.prune(olderThan: t(8 * 3600))
  #expect(board.sessions["a"] != nil)
}

@Test func `a repeated stop keeps its first time and a missing message keeps the previous one`() {
  var board = SessionBoard()
  board.apply(ev(.stop, "a", at: 10, last: "Premier."))
  board.apply(ev(.stop, "a", at: 40))
  #expect(board.sessions["a"]?.phase == .waiting(.finished, since: t(10)))
  #expect(board.sessions["a"]?.lastAssistantMessage == "Premier.")
}

@Test func `an empty cwd gives a generic project name`() {
  var board = SessionBoard()
  board.apply(ev(.stop, "a", at: 10, cwd: ""))
  #expect(board.sessions["a"]?.projectName == "Session")
}

@Test func `idle prompt turns an abandoned permission wait into finished and keeps its start`() {
  var board = SessionBoard()
  board.apply(ev(.userPromptSubmit, "a", at: 0))
  board.apply(ev(.permissionRequest, "a", at: 10, tool: "Bash"))
  board.apply(ev(.notification, "a", at: 70, notif: "idle_prompt"))
  #expect(board.sessions["a"]?.phase == .waiting(.finished, since: t(10)))
  #expect(board.sessions["a"]?.waitingOn == nil)
}

@Test func `a late prompt written before the session ended does not revive it`() {
  var board = SessionBoard()
  board.apply(ev(.stop, "a", at: 90))
  board.apply(ev(.sessionEnd, "a", at: 100))
  board.apply(ev(.userPromptSubmit, "a", at: 95))
  #expect(board.sessions["a"] == nil)
  board.apply(ev(.userPromptSubmit, "a", at: 120))
  #expect(board.sessions["a"]?.phase == .working(since: t(120)))
}
