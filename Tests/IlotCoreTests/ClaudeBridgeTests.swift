import Foundation
import Testing
@testable import IlotCore

@Test func `arguments disable tools, persistence and user settings, and carry no prompt`() {
  // Le prompt passe par l’entrée standard : il n’apparaît ni dans `ps` ni dans la liste des arguments.
  #expect(ClaudeBridge.arguments == ["-p", "--model", "haiku", "--output-format", "json", "--tools", "",
                                     "--no-session-persistence", "--setting-sources", "", "--strict-mcp-config"])
}

@Test func `prompt carries the project, the prompts and the last answer`() {
  let digest = TranscriptDigest(firstPrompt: "Ajoute l'export PDF", recentPrompts: ["Ajoute l'export PDF", "Teste les multi-pages"], lastAssistantText: "ancienne réponse")
  let prompt = ClaudeBridge.prompt(project: "pdf-final-app", digest: digest, lastAssistant: "L'export fonctionne.")
  #expect(prompt.contains("Projet : pdf-final-app"))
  #expect(prompt.contains("- Teste les multi-pages"))
  #expect(prompt.contains("L'export fonctionne."))
  #expect(!prompt.contains("ancienne réponse"))
  #expect(prompt.contains(#"{"objectif": "...", "fait": "...", "prochain_geste": "..."}"#))
}

@Test func `parses the JSON answer even with text around it`() throws {
  let inner = "Voici :\n```json\n{\"objectif\": \"Livrer l'export PDF vendredi.\", \"fait\": \"L'export marche.\", \"prochain_geste\": \"Teste une facture multi-pages.\"}\n```"
  let wrapper = try JSONSerialization.data(withJSONObject: ["type": "result", "is_error": false, "result": inner])
  let brief = ClaudeBridge.parse(stdout: wrapper)
  #expect(brief == ContextBrief(objective: "Livrer l'export PDF vendredi.", done: "L'export marche.", nextMove: "Teste une facture multi-pages.", isAI: true))
}

@Test func `an error or an unusable answer yields nothing`() throws {
  let failed = try JSONSerialization.data(withJSONObject: ["type": "result", "is_error": true, "result": "Failed to authenticate: OAuth session expired"])
  #expect(ClaudeBridge.parse(stdout: failed) == nil)
  let vague = try JSONSerialization.data(withJSONObject: ["is_error": false, "result": "Je ne sais pas."])
  #expect(ClaudeBridge.parse(stdout: vague) == nil)
  #expect(ClaudeBridge.parse(stdout: Data()) == nil)
}

@Test func `executable lookup returns the first existing candidate`() throws {
  let home = FileManager.default.temporaryDirectory.appendingPathComponent("ilot-" + UUID().uuidString)
  let bin = home.appendingPathComponent(".local/bin")
  try FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)
  #expect(ClaudeBridge.locateExecutable(home: home, systemCandidates: []) == nil)
  let exe = bin.appendingPathComponent("claude")
  try Data("#!/bin/sh\n".utf8).write(to: exe)
  try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: exe.path)
  #expect(ClaudeBridge.locateExecutable(home: home, systemCandidates: [])?.path == exe.path)
}
