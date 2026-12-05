import Foundation
import Testing
@testable import IlotCore

private let sample = [
  #"{"type":"custom-title","customTitle":"Export PDF","sessionId":"s1"}"#,
  #"{"type":"user","isSidechain":false,"message":{"role":"user","content":[{"type":"text","text":"<system-reminder>à ignorer</system-reminder>"},{"type":"text","text":"Ajoute l'export PDF des factures pour la recette de vendredi."}]}}"#,
  #"{"type":"assistant","isSidechain":false,"message":{"role":"assistant","content":[{"type":"thinking","thinking":"…"},{"type":"tool_use","name":"Read","input":{}}]}}"#,
  #"{"type":"user","isSidechain":false,"message":{"role":"user","content":[{"type":"tool_result","content":"ok"}]}}"#,
  #"{"type":"assistant","isSidechain":true,"message":{"role":"assistant","content":[{"type":"text","text":"Réponse d'un sous-agent, à ignorer."}]}}"#,
  #"{"type":"assistant","isSidechain":false,"message":{"role":"assistant","content":[{"type":"text","text":"L'export fonctionne. Il reste à tester les factures multi-pages."}]}}"#,
  #"{"type":"user","isSidechain":false,"message":{"role":"user","content":"Teste les multi-pages."}}"#,
  "ligne cassée",
].joined(separator: "\n")

@Test func `digest keeps real prompts and the last assistant text`() {
  let digest = Transcript.digest(jsonl: sample)
  #expect(digest.firstPrompt == "Ajoute l'export PDF des factures pour la recette de vendredi.")
  #expect(digest.recentPrompts == ["Ajoute l'export PDF des factures pour la recette de vendredi.", "Teste les multi-pages."])
  #expect(digest.lastAssistantText == "L'export fonctionne. Il reste à tester les factures multi-pages.")
}

@Test func `digest keeps only the most recent prompts`() {
  let lines = (1...8).map { #"{"type":"user","message":{"content":"demande \#($0)"}}"# }.joined(separator: "\n")
  let digest = Transcript.digest(jsonl: lines, maxPrompts: 3)
  #expect(digest.firstPrompt == "demande 1")
  #expect(digest.recentPrompts == ["demande 6", "demande 7", "demande 8"])
}

@Test func `heuristic brief uses the first prompt and the first sentence of the last answer`() {
  let session = Session(id: "s1", cwd: "/dev/pdf-final-app", lastAssistantMessage: "L'export fonctionne. Il reste à tester.",
                        phase: .waiting(.finished, since: Date(timeIntervalSince1970: 0)))
  let brief = ContextBrief.heuristic(session: session, digest: Transcript.digest(jsonl: sample))
  #expect(brief.objective == "Ajoute l'export PDF des factures pour la recette de vendredi.")
  #expect(brief.done == "L'export fonctionne.")
  #expect(brief.nextMove == "Relire le résultat et donner la suite.")
  #expect(brief.isAI == false)
}

@Test func `heuristic brief works without a transcript and adapts the next move`() {
  let session = Session(id: "s1", cwd: "/dev/pdf-final-app", firstPrompt: "Corrige le bug\nde connexion",
                        phase: .waiting(.permission, since: Date(timeIntervalSince1970: 0)))
  let brief = ContextBrief.heuristic(session: session, digest: nil)
  #expect(brief.objective == "Corrige le bug de connexion")
  #expect(brief.done == "Pas encore de réponse.")
  #expect(brief.nextMove == "Autoriser ou refuser l’action demandée.")
}

@Test func `clip flattens and truncates`() {
  #expect(ContextBrief.clip("abc\ndef", 20) == "abc def")
  #expect(ContextBrief.clip("abcdefghij", 5) == "abcd…")
}
