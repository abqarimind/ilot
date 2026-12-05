import Foundation
import Testing
@testable import IlotCore

private func userLine(_ text: String, extra: String = "") -> String {
  #"{"type":"user","message":{"role":"user","content":"\#(text)"}\#(extra)}"#
}

private func assistantLine(_ text: String) -> String {
  #"{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"\#(text)"}]}}"#
}

@Test func `meta, compact summary and interrupted entries are skipped`() {
  let jsonl = [
    userLine("Vraie demande"),
    userLine("Caveat local", extra: #","isMeta":true"#),
    userLine("Résumé de compaction", extra: #","isCompactSummary":true"#),
    userLine("[Request interrupted by user]"),
    assistantLine("Réponse"),
  ].joined(separator: "\n")
  let digest = Transcript.digest(jsonl: jsonl)
  #expect(digest.recentPrompts == ["Vraie demande"])
  #expect(digest.firstPrompt == "Vraie demande")
  #expect(digest.lastAssistantText == "Réponse")
}

@Test func `a large file is digested from its head and its tail only`() throws {
  let filler = assistantLine(String(repeating: "m", count: 1_000))
  var lines = [userLine("Première demande"), assistantLine("Début")]
  lines += Array(repeating: filler, count: 3_000)
  lines += [userLine("Dernière demande"), assistantLine("Réponse finale")]
  let url = FileManager.default.temporaryDirectory.appendingPathComponent("ilot-" + UUID().uuidString + ".jsonl")
  try Data((lines.joined(separator: "\n") + "\n").utf8).write(to: url)
  let size = try #require(try FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int)
  #expect(size > 2_359_296)
  let digest = Transcript.digest(fileAt: url)
  #expect(digest.firstPrompt == "Première demande")
  #expect(digest.recentPrompts.last == "Dernière demande")
  #expect(digest.lastAssistantText == "Réponse finale")
}

@Test func `a small file is read whole and an unreadable one gives an empty digest`() throws {
  let url = FileManager.default.temporaryDirectory.appendingPathComponent("ilot-" + UUID().uuidString + ".jsonl")
  try Data([userLine("Seule demande"), assistantLine("Ok")].joined(separator: "\n").utf8).write(to: url)
  #expect(Transcript.digest(fileAt: url).recentPrompts == ["Seule demande"])
  #expect(Transcript.digest(fileAt: url.appendingPathExtension("absent")) == TranscriptDigest())
}

@Test func `a tail without prompts does not pass old prompts off as recent`() throws {
  let url = FileManager.default.temporaryDirectory.appendingPathComponent("ilot-" + UUID().uuidString + ".jsonl")
  let first = #"{"type":"user","message":{"content":"Première demande"}}"# + "\n"
  let filler = #"{"type":"assistant","message":{"content":[{"type":"text","text":"sortie d'outil"}]}}"# + "\n"
  try Data((first + String(repeating: filler, count: 2_000)).utf8).write(to: url)
  let digest = Transcript.digest(fileAt: url, headBytes: 1_000, tailBytes: 1_000)
  #expect(digest.firstPrompt == "Première demande")
  #expect(digest.recentPrompts.isEmpty)
}
