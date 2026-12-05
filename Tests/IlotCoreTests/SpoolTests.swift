import Foundation
import Testing
@testable import IlotCore

private func tempDir() throws -> URL {
  let url = FileManager.default.temporaryDirectory.appendingPathComponent("ilot-" + UUID().uuidString)
  try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
  return url
}

private func append(_ text: String, to url: URL) throws {
  if !FileManager.default.fileExists(atPath: url.path) { FileManager.default.createFile(atPath: url.path, contents: nil) }
  let handle = try FileHandle(forWritingTo: url)
  defer { try? handle.close() }
  try handle.seekToEnd()
  try handle.write(contentsOf: Data(text.utf8))
}

private let stopLine = #"{"ts":10,"payload":{"hook_event_name":"Stop","session_id":"s1","cwd":"/p"}}"#

@Test func `reader returns only new complete lines`() throws {
  let file = try tempDir().appendingPathComponent("events.jsonl")
  var reader = SpoolReader(url: file)
  #expect(reader.readNew().isEmpty)
  try append(stopLine + "\n", to: file)
  #expect(reader.readNew().map(\.sessionID) == ["s1"])
  #expect(reader.readNew().isEmpty)
  let half = stopLine.prefix(30)
  try append(String(half), to: file)
  #expect(reader.readNew().isEmpty)
  try append(String(stopLine.dropFirst(30)) + "\nligne cassée\n", to: file)
  #expect(reader.readNew().count == 1)
}

@Test func `reader restarts when the file is truncated`() throws {
  let file = try tempDir().appendingPathComponent("events.jsonl")
  var reader = SpoolReader(url: file)
  try append(stopLine + "\n" + stopLine + "\n", to: file)
  #expect(reader.readNew().count == 2)
  try Data((stopLine + "\n").utf8).write(to: file)
  #expect(reader.readNew().count == 1)
}

private func runHook(home: URL, stdin: String, arguments: [String] = [], env: [String: String] = [:]) throws {
  let script = home.appendingPathComponent("ilot-hook.sh")
  try HookScript.source.write(to: script, atomically: true, encoding: .utf8)
  let process = Process()
  process.executableURL = URL(fileURLWithPath: "/bin/sh")
  process.arguments = [script.path] + arguments
  process.environment = ["HOME": home.path, "PATH": "/usr/bin:/bin"].merging(env) { _, new in new }
  let output = Pipe()
  // Entrée via un fichier : un tube bloquerait l'écriture au-delà de 64 Ko tant que le script ne lit pas, et un tube fermé tuerait le test si le script sort sans lire.
  let inputFile = home.appendingPathComponent("stdin.json")
  try Data(stdin.utf8).write(to: inputFile)
  process.standardInput = try FileHandle(forReadingFrom: inputFile)
  process.standardOutput = output
  try process.run()
  process.waitUntilExit()
  #expect(process.terminationStatus == 0)
  #expect(output.fileHandleForReading.readDataToEndOfFile().isEmpty, "le hook ne doit rien écrire sur stdout")
}

@Test func `light mode keeps only the identifiers of a large payload`() throws {
  let home = try tempDir()
  let big = String(repeating: "x", count: 100_000)
  try runHook(home: home, stdin: #"{"session_id":"s7","agent_id":"sub1","cwd":"/p","hook_event_name":"PostToolUse","tool_name":"Bash","tool_input":{"command":"echo \"agent_id\": \"faux\""},"tool_response":"\#(big)","other":{"session_id":"faux"}}"#, arguments: ["light"])
  let spool = home.appendingPathComponent("Library/Application Support/Ilot/events.jsonl")
  let size = try #require(try FileManager.default.attributesOfItem(atPath: spool.path)[.size] as? Int)
  #expect(size < 300)
  var reader = SpoolReader(url: spool)
  let events = reader.readNew()
  #expect(events.map(\.kind) == [.postToolUse])
  #expect(events.map(\.sessionID) == ["s7"])
  #expect(events.first?.agentID == "sub1")
  #expect(events.first?.toolName == "Bash")
}

@Test func `light mode without agent leaves agent nil`() throws {
  let home = try tempDir()
  try runHook(home: home, stdin: #"{"session_id":"s8","hook_event_name":"PostToolUse","tool_name":"Read"}"#, arguments: ["light"])
  var reader = SpoolReader(url: home.appendingPathComponent("Library/Application Support/Ilot/events.jsonl"))
  let event = try #require(reader.readNew().first)
  #expect(event.agentID == nil)
  #expect(event.toolName == "Read")
}

@Test func `timestamps carry milliseconds`() throws {
  let home = try tempDir()
  try runHook(home: home, stdin: #"{"hook_event_name":"Stop","session_id":"s1"}"#)
  let text = try String(contentsOf: home.appendingPathComponent("Library/Application Support/Ilot/events.jsonl"), encoding: .utf8)
  #expect(text.contains(/^\{"ts":\d+\.\d{3},/))
}

@Test func `hook script appends one parseable line even for multi-line input`() throws {
  let home = try tempDir()
  try runHook(home: home, stdin: "{\n  \"hook_event_name\": \"Stop\",\n  \"session_id\": \"s9\",\n  \"cwd\": \"/tmp/p\"\n}\n")
  let spool = home.appendingPathComponent("Library/Application Support/Ilot/events.jsonl")
  var reader = SpoolReader(url: spool)
  let events = reader.readNew()
  #expect(events.map(\.sessionID) == ["s9"])
  #expect(events.first?.kind == .stop)
}

@Test func `hook script does nothing for the bridge or for empty input`() throws {
  let home = try tempDir()
  try runHook(home: home, stdin: #"{"hook_event_name":"Stop","session_id":"s1"}"#, env: ["ILOT_BRIDGE": "1"])
  try runHook(home: home, stdin: "")
  let spool = home.appendingPathComponent("Library/Application Support/Ilot/events.jsonl")
  #expect(!FileManager.default.fileExists(atPath: spool.path))
}

@Test func `timestamps stay valid JSON under a French locale`() throws {
  let home = try tempDir()
  try runHook(home: home, stdin: #"{"hook_event_name":"Stop","session_id":"s1"}"#, env: ["LC_ALL": "fr_FR.UTF-8", "LANG": "fr_FR.UTF-8"])
  let spool = home.appendingPathComponent("Library/Application Support/Ilot/events.jsonl")
  let text = try String(contentsOf: spool, encoding: .utf8)
  #expect(text.contains(/^\{"ts":\d+\.\d{3},/))
  var reader = SpoolReader(url: spool)
  #expect(reader.readNew().map(\.sessionID) == ["s1"])
}

@Test func `parallel hooks never interleave their lines`() throws {
  let home = try tempDir()
  let script = home.appendingPathComponent("ilot-hook.sh")
  try HookScript.source.write(to: script, atomically: true, encoding: .utf8)
  let big = String(repeating: "é", count: 15_000)
  let full = Data(#"{"hook_event_name":"Stop","session_id":"gros","cwd":"/p","last_assistant_message":"\#(big)"}"#.utf8)
  let light = Data(#"{"session_id":"leger","hook_event_name":"PostToolUse","tool_name":"Bash"}"#.utf8)
  let fullFile = home.appendingPathComponent("full.json")
  let lightFile = home.appendingPathComponent("light.json")
  try full.write(to: fullFile)
  try light.write(to: lightFile)

  var processes: [Process] = []
  // 40 hooks à la fois : assez pour se croiser, assez peu pour qu’aucun n’attende le verrou 3 s (au-delà, le hook
  // renonce à écrire, par choix) sur une machine de CI chargée.
  for index in 0..<40 {
    let isFull = index % 4 == 0
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/bin/sh")
    process.arguments = [script.path] + (isFull ? [] : ["light"])
    process.environment = ["HOME": home.path, "PATH": "/usr/bin:/bin"]
    process.standardInput = try FileHandle(forReadingFrom: isFull ? fullFile : lightFile)
    process.standardOutput = FileHandle.nullDevice
    try process.run()
    processes.append(process)
  }
  for process in processes { process.waitUntilExit() }

  let spool = home.appendingPathComponent("Library/Application Support/Ilot/events.jsonl")
  let lines = try String(contentsOf: spool, encoding: .utf8).split(separator: "\n")
  #expect(lines.count == 40)
  #expect(lines.allSatisfy { HookEvent.parse(line: String($0)) != nil })
}

@Test func `a large spool is read in linear time`() throws {
  let filler = String(repeating: "x", count: 120)
  let line = #"{"ts":10,"payload":{"hook_event_name":"Stop","session_id":"s1","cwd":"/p","pad":"\#(filler)"}}"# + "\n"
  func timeToRead(_ count: Int) throws -> Duration {
    let file = try tempDir().appendingPathComponent("events.jsonl")
    try Data(String(repeating: line, count: count).utf8).write(to: file)
    var best = Duration.seconds(3600)
    for _ in 0..<3 {
      var reader = SpoolReader(url: file)
      let start = ContinuousClock.now
      let events = reader.readNew()
      #expect(events.count == count)
      best = min(best, ContinuousClock.now - start)
    }
    return best
  }
  // On mesure la croissance, pas un temps absolu (les autres tests tournent en parallèle) : meilleur de trois essais,
  // et quadrupler le volume doit rester loin de seize fois le temps (linéaire ≈ 4×, quadratique ≈ 16×).
  let small = try timeToRead(10_000)
  let large = try timeToRead(40_000)
  #expect(large < small * 8)
}

@Test func `a tail window skips old lines on the first read only`() throws {
  let file = try tempDir().appendingPathComponent("events.jsonl")
  let old = #"{"ts":1,"payload":{"hook_event_name":"Stop","session_id":"ancien","cwd":"/p"}}"# + "\n"
  let recent = #"{"ts":2,"payload":{"hook_event_name":"Stop","session_id":"récent","cwd":"/p"}}"# + "\n"
  try Data((String(repeating: old, count: 200) + recent).utf8).write(to: file)
  var reader = SpoolReader(url: file, tailWindow: UInt64(recent.utf8.count + 30))
  #expect(reader.readNew().map(\.sessionID) == ["récent"])
  try append(old, to: file)
  #expect(reader.readNew().map(\.sessionID) == ["ancien"])
}
