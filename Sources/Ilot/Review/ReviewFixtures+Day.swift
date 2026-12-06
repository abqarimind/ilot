#if DEBUG
import Foundation
import IlotCore

/// Une journée chargée, sans séance : du travail de nuit, une matinée creuse, un après-midi d’allers-retours sur un
/// projet, une notification de tâche coupée en plein milieu, une commande, une session qui change de dossier, une
/// question posée par l’outil `AskUserQuestion` et une réponse en Markdown. Données inventées, comme les autres.
extension ReviewFixtures {
  static let crowdedLive: [Session] = [
    Session(id: "c", cwd: site, lastPrompt: "Refais la grille de la page d’accueil",
            lastAssistantMessage: "Faut-il garder le bandeau des actualités sur mobile ?",
            phase: .waiting(.question, since: at(today, 14, 47))),
    Session(id: "a", cwd: ruche, lastPrompt: "Lance la migration sur la base de test",
            lastAssistantMessage: "La migration est passée sur la base de test : 1 204 ruchers, aucune erreur.",
            phase: .waiting(.finished, since: at(today, 14, 52))),
    Session(id: "b", cwd: crm, lastPrompt: "Vérifie le format des dates dans l’export",
            lastAssistantMessage: "Les dates sont au format ISO.", phase: .waiting(.finished, since: at(today, 10, 2))),
    Session(id: "d", cwd: carnet, lastPrompt: "Ajoute l’index des notes",
            lastAssistantMessage: "L’index est en place.", phase: .waiting(.finished, since: at(today, 10, 26))),
    Session(id: "e", cwd: herbier, lastPrompt: "Montre-moi la structure du dossier",
            lastAssistantMessage: "Voici la structure.", phase: .waiting(.finished, since: at(today, 12, 42))),
    Session(id: "f", cwd: phare, lastPrompt: "Oui, corrige et ouvre la PR", phase: .working(since: at(today, 15, 8))),
  ]

  static func crowdedRecords(_ d: Date) -> [ActivityRecord] {
    [
      // La nuit : deux relances, puis les agents attendent jusqu’au matin.
      record(d, 0, 4, .prompt, "b", crm, "Termine l’export avant demain"),
      record(d, 0, 10, .prompt, "a", ruche, "Relis la migration une dernière fois"),
      record(d, 0, 24, .stop, "a", ruche, "La migration est relue."),
      record(d, 0, 31, .stop, "b", crm, "L’export est prêt."),
      // Le matin.
      record(d, 9, 50, .prompt, "b", crm, "Vérifie le format des dates dans l’export"),
      record(d, 10, 2, .stop, "b", crm, "Les dates sont au format ISO."),
      record(d, 10, 20, .prompt, "d", carnet, "Ajoute l’index des notes"),
      record(d, 10, 26, .stop, "d", carnet, "L’index est en place."),
      // Une session ouverte un dossier trop haut, qui descend dans le site : elle compte pour le site.
      record(d, 11, 10, .prompt, "h", "/Users/demo/dev", "Trouve le dossier du site"),
      record(d, 11, 12, .stop, "h", "/Users/demo/dev", "Le site est dans delta-site."),
      record(d, 11, 15, .prompt, "h", site, "Lis la grille actuelle"),
      record(d, 11, 22, .stop, "h", site, "La grille actuelle a deux colonnes."),
      // L’après-midi : des allers-retours sur le site.
      record(d, 12, 30, .prompt, "c", site, "Propose trois grilles pour l’accueil"),
      record(d, 12, 41, .prompt, "e", herbier, "Montre-moi la structure du dossier"),
      record(d, 12, 42, .stop, "e", herbier, "Voici la structure."),
      record(d, 12, 58, .stop, "c", site, "Voici trois grilles."),
      // Le journal coupe un texte à 280 caractères : la balise fermante manque.
      record(d, 13, 5, .prompt, "c", site,
             "<task-notification>\n<task-id>b6dr3mef7</task-id>\n<status>completed</status>\n<summary>Background "
               + "command \"npm run capture\" completed (exit code 0)</summary>\n<result>Capture des trois grilles"),
      record(d, 13, 9, .permission, "c", site, extra: "AskUserQuestion"), record(d, 13, 11, .work, "c", site),
      record(d, 13, 15, .stop, "c", site,
             "## Les captures\n\nJ’ai pris **les trois grilles** en clair et en sombre. La deuxième déborde sous 600 px."),
      record(d, 13, 30, .prompt, "c", site,
             "Je ne sais pas si la grille à trois colonnes tient sur mobile, qu’en penses-tu ?"),
      record(d, 13, 34, .stop, "c", site, "Elle tient si on passe à une colonne sous 600 px."),
      record(d, 13, 40, .prompt, "c", site, "Oui, garde-la"),
      record(d, 13, 41, .stop, "c", site, "C’est fait."),
      record(d, 13, 55, .prompt, "c", site, "<command-name>/review</command-name>"),
      record(d, 14, 10, .stop, "c", site, "Deux remarques sur la grille."),
      record(d, 14, 20, .prompt, "a", ruche, "Lance la migration sur la base de test"),
      record(d, 14, 22, .permission, "a", ruche, extra: "Bash"), record(d, 14, 30, .work, "a", ruche),
      record(d, 14, 40, .prompt, "c", site, "Refais la grille de la page d’accueil"),
      record(d, 14, 47, .question, "c", site, "Faut-il garder le bandeau des actualités sur mobile ?"),
      record(d, 14, 52, .stop, "a", ruche, "La migration est passée sur la base de test."),
      record(d, 15, 2, .prompt, "f", phare, "Récupère les nouveautés du dépôt et résume-les"),
      record(d, 15, 4, .stop, "f", phare, "Trois nouveautés, dont une régression."),
      record(d, 15, 8, .prompt, "f", phare, "Oui, corrige et ouvre la PR"),
    ]
  }
}
#endif
