import Foundation
import Testing
@testable import IlotCore

private func fakeExecutable(_ body: String) throws -> URL {
  let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ilot-" + UUID().uuidString)
  try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
  let exe = dir.appendingPathComponent("claude")
  try Data(("#!/bin/sh\n" + body + "\n").utf8).write(to: exe)
  try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: exe.path)
  return exe
}

@Test func `run gives up on a process that hangs`() async throws {
  let exe = try fakeExecutable("sleep 30")
  let start = ContinuousClock.now
  let brief = await ClaudeBridge.run(executable: exe, prompt: "x", timeout: .milliseconds(300))
  #expect(brief == nil)
  // Bien en deçà des 30 s du faux `claude` : la preuve qu’il a été arrêté, avec de la marge pour une machine chargée.
  #expect(ContinuousClock.now - start < .seconds(10))
}

@Test func `run returns the brief and marks the child as the bridge`() async throws {
  let json = #"{"is_error":false,"result":"{\"objectif\":\"a\",\"fait\":\"b\",\"prochain_geste\":\"c\"}"}"#
  let exe = try fakeExecutable("[ \"$ILOT_BRIDGE\" = 1 ] && [ \"$(cat)\" = x ] && printf '%s' '\(json)'")
  let brief = await ClaudeBridge.run(executable: exe, prompt: "x")
  #expect(brief == ContextBrief(objective: "a", done: "b", nextMove: "c", isAI: true))
}

@Test func `run stops the process when the task is cancelled`() async throws {
  let exe = try fakeExecutable("sleep 30")
  let start = ContinuousClock.now
  let task = Task { await ClaudeBridge.run(executable: exe, prompt: "x") }
  try await Task.sleep(for: .milliseconds(300))
  task.cancel()
  #expect(await task.value == nil)
  // Bien en deçà des 30 s du faux `claude` : la preuve qu’il a été arrêté, avec de la marge pour une machine chargée.
  #expect(ContinuousClock.now - start < .seconds(10))
}

@Test func `child PATH starts with the executable directory and the usual install prefixes`() {
  let exe = URL(fileURLWithPath: "/somewhere/bin/claude")
  let path = ClaudeBridge.childPath(executable: exe, existing: "/usr/bin:/bin")
  #expect(path == "/somewhere/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin")
}

@Test func `executable lookup also finds the local claude install`() throws {
  let home = FileManager.default.temporaryDirectory.appendingPathComponent("ilot-" + UUID().uuidString)
  let dir = home.appendingPathComponent(".claude/local")
  try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
  let exe = dir.appendingPathComponent("claude")
  try Data("#!/bin/sh\n".utf8).write(to: exe)
  try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: exe.path)
  #expect(ClaudeBridge.locateExecutable(home: home, systemCandidates: [])?.path == exe.path)
}

@Test func `parse clips long values and rejects empty ones`() throws {
  let long = String(repeating: "a", count: 400)
  func wrap(_ a: String, _ b: String, _ c: String) throws -> Data {
    let inner = try JSONSerialization.data(withJSONObject: ["objectif": a, "fait": b, "prochain_geste": c])
    return try JSONSerialization.data(withJSONObject: ["is_error": false, "result": String(decoding: inner, as: UTF8.self)])
  }
  let brief = try #require(ClaudeBridge.parse(stdout: try wrap("  " + long + " ", "b", "c")))
  #expect(brief.objective == ContextBrief.clip(long, 160))
  #expect(brief.objective.count <= 160)
  #expect(ClaudeBridge.parse(stdout: try wrap("a", "   ", "c")) == nil)
}

/// Faux `claude` qui renvoie ses arguments et son entrée standard dans `result` (JSON échappé par awk).
private let echoStdin = #"""
  body=$(awk 'BEGIN { ORS = "\\n" } { gsub(/"/, "\\\""); print }')
  printf '{"is_error":false,"result":"%s|%s"}' "$*" "$body"
  """#

@Test func `the prompt goes to the child on stdin, never in its arguments`() async throws {
  let exe = try fakeExecutable(echoStdin)
  let prompt = "Journée du « lundi ».\nDeux \"guillemets\" ; fin.\n"
  let text = await ClaudeBridge.runText(executable: exe, prompt: prompt)
  let args = ClaudeBridge.arguments.joined(separator: " ")
  #expect(text == .success(args + "|" + prompt))
  // Un long prompt (plus qu’un tube n’en garde) passe entier.
  let long = String(repeating: "Une ligne de journal assez longue pour remplir le tampon.\n", count: 3_000)
  #expect(await ClaudeBridge.runText(executable: exe, prompt: long) == .success(args + "|" + long))
}

@Test func `the brief call also sends its prompt on stdin`() async throws {
  let json = #"{"is_error":false,"result":"{\"objectif\":\"a\",\"fait\":\"b\",\"prochain_geste\":\"c\"}"}"#
  let exe = try fakeExecutable("[ $# -eq 11 ] && [ \"$(cat)\" = 'Résume « ça »' ] && printf '%s' '\(json)'")
  #expect(await ClaudeBridge.run(executable: exe, prompt: "Résume « ça »") != nil)
}
