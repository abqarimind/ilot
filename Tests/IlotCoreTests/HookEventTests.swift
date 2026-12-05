import Foundation
import Testing
@testable import IlotCore

@Test func `parses a Stop line`() {
  let line = #"{"ts":1796333000,"payload":{"session_id":"s1","transcript_path":"/t/s1.jsonl","cwd":"/Users/me/dev/pdf-final-app","hook_event_name":"Stop","last_assistant_message":"C'est fait.","background_tasks":[],"session_crons":[]}}"#
  let event = HookEvent.parse(line: line)
  #expect(event?.kind == .stop)
  #expect(event?.sessionID == "s1")
  #expect(event?.cwd == "/Users/me/dev/pdf-final-app")
  #expect(event?.transcriptPath == "/t/s1.jsonl")
  #expect(event?.lastAssistantMessage == "C'est fait.")
  #expect(event?.hasBackgroundWork == false)
  #expect(event?.at == Date(timeIntervalSince1970: 1_796_333_000))
}

@Test func `a Stop with background tasks reports background work`() {
  let line = #"{"ts":1,"payload":{"session_id":"s1","cwd":"/p","hook_event_name":"Stop","background_tasks":[{"id":"t1","type":"shell","status":"running"}]}}"#
  #expect(HookEvent.parse(line: line)?.hasBackgroundWork == true)
}

@Test func `parses prompt and notification type`() {
  let prompt = #"{"ts":2,"payload":{"session_id":"s1","cwd":"/p","hook_event_name":"UserPromptSubmit","prompt":"Ajoute l'export PDF","session_title":"Export"}}"#
  #expect(HookEvent.parse(line: prompt)?.prompt == "Ajoute l'export PDF")
  #expect(HookEvent.parse(line: prompt)?.sessionTitle == "Export")
  let notif = #"{"ts":3,"payload":{"session_id":"s1","cwd":"/p","hook_event_name":"Notification","notification_type":"permission_prompt","message":"Claude needs your permission"}}"#
  #expect(HookEvent.parse(line: notif)?.kind == .notification)
  #expect(HookEvent.parse(line: notif)?.notificationType == "permission_prompt")
}

@Test(arguments: ["", "pas du json", #"{"ts":1}"#, #"{"ts":1,"payload":{"hook_event_name":"Inconnu","session_id":"s"}}"#, #"{"ts":1,"payload":{"hook_event_name":"Stop"}}"#])
func `malformed or unknown lines are ignored`(line: String) {
  #expect(HookEvent.parse(line: line) == nil)
}

@Test func `parses agent id and tool name`() {
  let line = #"{"ts":5,"payload":{"session_id":"s1","cwd":"/p","hook_event_name":"PermissionRequest","agent_id":"x","tool_name":"Bash"}}"#
  #expect(HookEvent.parse(line: line)?.agentID == "x")
  #expect(HookEvent.parse(line: line)?.toolName == "Bash")
}

@Test func `a fractional timestamp is kept`() {
  let line = #"{"ts":1796333000.25,"payload":{"session_id":"s1","cwd":"/p","hook_event_name":"Stop"}}"#
  #expect(HookEvent.parse(line: line)?.at == Date(timeIntervalSince1970: 1_796_333_000.25))
}
