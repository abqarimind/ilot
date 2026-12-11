import Foundation
import Testing
@testable import IlotCore

@Test func `a typed request stays a request, on one line`() {
  #expect(FeedPrompt.read("Refais la grille\nde l’accueil") == .request("Refais la grille de l’accueil"))
  #expect(FeedPrompt.read("  Oui, garde-la ") == .request("Oui, garde-la"))
  #expect(FeedPrompt.read(nil) == .none)
  #expect(FeedPrompt.read("   ") == .none)
  // Un chevron au milieu d’une phrase n’en fait pas un message automatique.
  #expect(FeedPrompt.read("Compare a < b") == .request("Compare a < b"))
}

@Test func `machine prompts are read by their opening tag, even when cut`() {
  // Le journal coupe à 280 caractères : la balise fermante peut manquer.
  #expect(FeedPrompt.read("<task-notification>\n<task-id>b6dr3mef7</task-id>\n<status>completed</status>\n<summ")
          == .taskNotification)
  #expect(FeedPrompt.read("<command-name>/review</command-name>") == .command("/review"))
  #expect(FeedPrompt.read("<command-message>review</command-message>\n<command-name>/review</command-name>")
          == .command("/review"))
  #expect(FeedPrompt.read("<command-name>/clear") == .command("/clear"))
  #expect(FeedPrompt.read("<local-command-stdout>Done</local-command-stdout>") == .automatic)
  #expect(FeedPrompt.read("<system-reminder>…") == .automatic)
}

@Test func `only a typed request counts as one`() {
  #expect(FeedPrompt.request("Fais-le").isRequest)
  #expect(!FeedPrompt.command("/review").isRequest)
  #expect(!FeedPrompt.taskNotification.isRequest)
}

@Test func `an answer is cut to its first readable sentence, without Markdown`() {
  #expect(FeedOutcome.sentence("## Les captures\n\nJ’ai pris **les trois grilles** en clair. La deuxième déborde.")
          == "J’ai pris les trois grilles en clair.")
  #expect(FeedOutcome.sentence("- `make test` passe\n- le build aussi") == "make test passe")
  #expect(FeedOutcome.sentence("C’est fait.") == "C’est fait.")
  #expect(FeedOutcome.sentence("Faut-il garder le bandeau ? Je pense que oui.") == "Faut-il garder le bandeau ?")
  // Un titre seul vaut mieux que rien.
  #expect(FeedOutcome.sentence("# Plan de migration") == "Plan de migration")
  #expect(FeedOutcome.sentence("  \n ") == nil)
  #expect(FeedOutcome.sentence(nil) == nil)
  // Une phrase très longue est coupée sur un mot.
  let long = String(repeating: "mot ", count: 60)
  #expect(FeedOutcome.sentence(long)!.count <= FeedOutcome.limit + 1)
  #expect(FeedOutcome.sentence(long)!.hasSuffix("…"))
  // « 1.2 » ou « v2.0 » ne coupent pas la phrase.
  #expect(FeedOutcome.sentence("Passé en v2.0 sans erreur. Ensuite ?") == "Passé en v2.0 sans erreur.")
}
