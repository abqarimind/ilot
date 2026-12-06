import Foundation
import Testing
@testable import IlotCore

private func assistant(_ model: String) -> String {
  #"{"type":"assistant","message":{"model":"\#(model)","content":[{"type":"text","text":"ok"}]}}"#
}

private let user = #"{"type":"user","message":{"content":"bonjour"}}"#

@Suite("Le modèle utilisé en ce moment")
struct ModelDetectorTests {
  @Test func `un identifiant de modèle se normalise`() {
    #expect(ModelDetector.normalize("claude-opus-5-5[1m]") == "claude-opus-5-5")
    #expect(ModelDetector.normalize("claude-sonnet-4-5-20250929") == "claude-sonnet-4-5")
    #expect(ModelDetector.normalize("claude-haiku-4-5-20251001[1m]") == "claude-haiku-4-5")
    #expect(ModelDetector.normalize(" Claude-Opus-5-5 ") == "claude-opus-5-5")
    #expect(ModelDetector.normalize("<synthetic>") == nil)
    #expect(ModelDetector.normalize("  ") == nil)
  }

  @Test func `un identifiant se rapproche du catalogue sans confondre les versions`() {
    let catalog = ["claude-opus-5", "claude-opus-5-5", "claude-sonnet-4-5"]
    #expect(ModelDetector.resolve("claude-opus-5-5", among: catalog) == "claude-opus-5-5")
    #expect(ModelDetector.resolve("claude-opus-5-5-20261001", among: catalog) == "claude-opus-5-5")
    #expect(ModelDetector.resolve("claude-opus-5-5", among: ["claude-opus-5"]) == nil)
    #expect(ModelDetector.resolve("claude-opus-55", among: ["claude-opus-5"]) == nil)
    #expect(ModelDetector.resolve("claude-sonnet-4-5", among: ["claude-sonnet-4-5-20250929"]) == "claude-sonnet-4-5-20250929")
    #expect(ModelDetector.resolve("claude-haiku-4-5", among: catalog) == nil)
  }

  @Test func `sans source, aucun modèle`() throws {
    let fake = try FakeClaude()
    defer { fake.remove() }
    #expect(ModelDetector.detect(fake.roots()) == nil)
  }

  @Test func `la source la plus récente gagne`() throws {
    let fake = try FakeClaude()
    defer { fake.remove() }
    try fake.write(#"{"sessionId":"local_a","model":"claude-opus-5-5[1m]"}"#, "desktop/u/o/local_a.json",
                   modified: Date(timeIntervalSince1970: 2_000_000))
    try fake.write(#"{"sessionId":"local_b","model":"claude-haiku-4-5"}"#, "desktop/u/o/local_b.json",
                   modified: Date(timeIntervalSince1970: 1_000_000))
    let transcript = try fake.write([user, assistant("claude-sonnet-4-5-20250929")].joined(separator: "\n") + "\n",
                                    "home/.claude/projects/-ruche/s1.jsonl", modified: Date(timeIntervalSince1970: 1_500_000))
    #expect(ModelDetector.detect(fake.roots()) == DetectedModel(id: "claude-opus-5-5", seenAt: Date(timeIntervalSince1970: 2_000_000)))

    try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 3_000_000)], ofItemAtPath: transcript.path)
    #expect(ModelDetector.detect(fake.roots()) == DetectedModel(id: "claude-sonnet-4-5", seenAt: Date(timeIntervalSince1970: 3_000_000)))
  }

  @Test func `le transcript donne le modèle de sa dernière ligne assistant, sans les lignes synthétiques`() throws {
    let fake = try FakeClaude()
    defer { fake.remove() }
    try fake.write([assistant("claude-haiku-4-5"), user].joined(separator: "\n"), "home/.claude/projects/-delta/ancien.jsonl",
                   modified: Date(timeIntervalSince1970: 1_000))
    let lines = [user, assistant("claude-haiku-4-5"), user, assistant("claude-opus-5-5[1m]"), assistant("<synthetic>"), user]
    try fake.write(lines.joined(separator: "\n") + "\n", "home/.claude/projects/-ruche/recent.jsonl",
                   modified: Date(timeIntervalSince1970: 2_000))
    #expect(ModelDetector.detect(fake.roots())?.id == "claude-opus-5-5")
  }

  @Test func `seule la fin d’un long transcript est lue`() throws {
    let fake = try FakeClaude()
    defer { fake.remove() }
    let filler = Array(repeating: user, count: 3_000)
    let lines = [assistant("claude-haiku-4-5")] + filler + [assistant("claude-opus-5-5"), user]
    try fake.write(lines.joined(separator: "\n"), "home/.claude/projects/-ruche/long.jsonl")
    #expect(ModelDetector.detect(fake.roots())?.id == "claude-opus-5-5")
  }

  @Test func `le modèle arrive dans l’inventaire`() throws {
    let fake = try FakeClaude()
    defer { fake.remove() }
    try fake.write(#"{"sessionId":"local_a","model":"claude-opus-5-5[1m]"}"#, "desktop/u/o/local_a.json",
                   modified: Date(timeIntervalSince1970: 2_000_000))
    #expect(fake.read().model?.id == "claude-opus-5-5")
  }
}
