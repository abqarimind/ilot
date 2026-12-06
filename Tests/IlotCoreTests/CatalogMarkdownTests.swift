import Foundation
import Testing
@testable import IlotCore

/// Une fiche complète, telle qu’on l’écrit dans `Catalogue/ardoise-mcp.md` (outil et modèle inventés).
let ardoiseMarkdown = """
# Ardoise MCP
type: connecteur
catégorie: pilotage
résumé: Lit et met à jour les tableaux de suivi Ardoise depuis une session.
lien: https://ardoise.example
prix: gratuit avec limite
montant: 12 € par mois au-delà de 3 tableaux
relevé: 2026-11-20
balises: macos, web, suivi
éditeur: entreprise
éditeur nom: Ardoise SAS
open source: non
licence: MIT
statut: recommandé
sensibilité: tous
vérifié: 2026-12-01
accès: écriture
hébergement: distant
compte: oui
quota: 200 appels par jour

## Pertinence
date: 2026-12-01
auteur: Le Rouage
avis: Utile dès qu’un projet a plus de trois personnes ; inutile en solo.

## Pertinence
date: 2026-12-04
auteur: Le Rouage
modèle: modele-texte-x
effet: moins utile
avis: Le modèle tient le suivi dans un simple fichier.
"""

let modelMarkdown = """
# Modèle Texte X
éditeur: Éditeur inventé
genre: texte et code
arrivée: 2026-12-03
changement: Tient un projet entier en mémoire de travail.
domaines: pilotage, développement
balises: suivi, planification
lien: https://exemple.example/annonce
"""

private func entry(_ markdown: String, id: String = "outil") -> CatalogEntry? {
  CatalogEntry.parse(markdown: markdown, id: id, origin: .bundled)
}

@Test func `a complete entry is read with every property and its connector details`() throws {
  let card = try #require(CatalogEntry.parse(markdown: ardoiseMarkdown, id: "ardoise-mcp", origin: .personal))
  #expect(card.id == "ardoise-mcp")
  #expect(card.name == "Ardoise MCP")
  #expect(card.kind == .connector)
  #expect(card.category == .steering)
  #expect(card.summary == "Lit et met à jour les tableaux de suivi Ardoise depuis une session.")
  #expect(card.link == URL(string: "https://ardoise.example"))
  #expect(card.price == .freemium)
  #expect(card.amount == "12 € par mois au-delà de 3 tableaux")
  #expect(card.amountDate == CatalogDay(iso: "2026-11-20"))
  #expect(card.tags == ["macos", "web", "suivi"])
  #expect(card.publisher == .company)
  #expect(card.publisherName == "Ardoise SAS")
  #expect(card.openSource == false)
  #expect(card.license == "MIT")
  #expect(card.status == .recommended)
  #expect(card.sensitivity == .all)
  #expect(card.verified == CatalogDay(iso: "2026-12-01"))
  #expect(card.details == .connector(access: .write, hosting: .remote, account: true, quota: "200 appels par jour"))
  #expect(card.origin == .personal)
  #expect(card.unknownKeys.isEmpty)
  #expect(card.relevance.count == 2)
  #expect(card.relevance[1].model == "modele-texte-x")
  #expect(card.relevance[1].effect == .lessUseful)
  #expect(card.relevance[1].author == "Le Rouage")
}

@Test func `each kind reads its own details`() throws {
  let skill = try #require(entry("# Pinceau\ntype: skill\ndéclenchement: « dessine-moi »\nremplacé par: pinceau-2"))
  #expect(skill.details == .skill(trigger: "« dessine-moi »", replacedBy: "pinceau-2"))
  let plugin = try #require(entry("# Malle\ntype: plugin\ncontenu: 3 skills et 1 connecteur"))
  #expect(plugin.details == .plugin(contents: "3 skills et 1 connecteur"))
  let software = try #require(entry("# Tablier\ntype: logiciel\nconnecteur: ardoise-mcp\noffre gratuite: 2 projets"))
  #expect(software.details == .software(connector: "ardoise-mcp", freeTier: "2 projets"))
  let playbook = try #require(entry("# Rituel\ntype: playbook\nplaybook: rituel\nétapes: 5"))
  #expect(playbook.details == .playbook(playbook: "rituel", steps: 5))
  let loose = try #require(entry("# Rituel\ntype: playbook\nétapes: cinq"))
  #expect(loose.details == .playbook(playbook: nil, steps: nil))
}

@Test func `keys and closed values ignore case and accents`() throws {
  let card = try #require(entry("""
  # Pinceau
  TYPE: Skill
  Categorie: DESIGN ET MARQUE
  Statut: depasse
  Editeur Nom: Atelier Pinceau
  OPEN SOURCE: Oui
  """))
  #expect(card.kind == .skill)
  #expect(card.category == .design)
  #expect(card.status == .outdated)
  #expect(card.publisherName == "Atelier Pinceau")
  #expect(card.openSource == true)
}

@Test func `an unknown key is set aside and never glued to the previous value`() throws {
  let card = try #require(entry("""
  # Pinceau
  type: skill
  résumé: Dessine des maquettes.
  couleur préférée: bleu
    et vert
  licence: MIT
  """))
  #expect(card.summary == "Dessine des maquettes.")
  #expect(card.unknownKeys == ["couleur préférée"])
  #expect(card.license == "MIT")
}

@Test func `an unknown closed value is left unspecified and an unknown type rejects the entry`() throws {
  let card = try #require(entry("""
  # Pinceau
  type: skill
  catégorie: jardinage
  prix: offert
  éditeur: voisin
  statut: excellent
  open source: peut-être
  sensibilité: certains
  """))
  #expect(card.category == nil)
  #expect(card.price == nil)
  #expect(card.publisher == nil)
  #expect(card.status == .toTry)
  #expect(card.openSource == nil)
  #expect(card.sensitivity == nil)
  #expect(entry("# Pinceau\ntype: robot") == nil)
  #expect(entry("# Pinceau\nrésumé: sans type") == nil)
  #expect(entry("type: skill\nrésumé: sans titre") == nil)
}

@Test func `only indented lines continue a value`() throws {
  let card = try #require(entry("""
  # Pinceau
  type: skill
  résumé: Dessine des maquettes
    à partir d’un croquis.
  Une phrase libre qui n’est pas une clé.
  https://pas-une-cle.example
  licence: MIT
  """))
  #expect(card.summary == "Dessine des maquettes\nà partir d’un croquis.")
  #expect(card.unknownKeys.isEmpty)
  #expect(card.license == "MIT")
}

@Test func `a link is kept only when it is https`() throws {
  #expect(try #require(entry("# Pinceau\ntype: skill\nlien: http://pinceau.example")).link == nil)
  #expect(try #require(entry("# Pinceau\ntype: skill\nlien: javascript:alert(1)")).link == nil)
  #expect(try #require(entry("# Pinceau\ntype: skill\nlien: pinceau.example")).link == nil)
  #expect(try #require(entry("# Pinceau\ntype: skill\nlien: https://pinceau.example/doc")).link
    == URL(string: "https://pinceau.example/doc"))
}

@Test func `dates must be written year month day`() throws {
  let card = try #require(entry("# Pinceau\ntype: skill\nvérifié: 01/12/2026\nrelevé: 2026-02-30"))
  #expect(card.verified == nil)
  #expect(card.amountDate == nil)
  let day = try #require(CatalogDay(iso: "2026-12-04"))
  #expect(day.year == 2026 && day.month == 12 && day.day == 4)
  #expect(day.iso == "2026-12-04")
  #expect(CatalogDay(iso: "2026-1-4") == nil)
  #expect(try #require(CatalogDay(iso: "2026-11-30")) < day)
}

@Test func `tags are slugs, without blanks or duplicates`() throws {
  let card = try #require(entry("# Pinceau\ntype: skill\nbalises: Maquette, , Gestion de projet, maquette, Écran"))
  #expect(card.tags == ["maquette", "gestion-de-projet", "ecran"])
}

@Test func `relevance is read in any order and the latest one is current`() throws {
  let card = try #require(entry("""
  # Pinceau
  type: skill

  ## Pertinence
  date: 2026-12-05
  auteur: Le Rouage
  avis: Le plus récent.

  ## Notes
  date: 2026-12-09
  auteur: Quelqu’un
  avis: Une autre section est ignorée.

  ## pertinence
  date: 2026-11-02
  auteur: Le Rouage
  avis: Le plus ancien.

  ## Pertinence
  date: 2026-12-05
  auteur: Le Rouage
  avis: Même jour, écrit plus bas.

  ## Pertinence
  auteur: Le Rouage
  avis: Sans date, ignorée.

  ## Pertinence
  date: 2026-12-06
  auteur: Le Rouage
  modèle: Modèle Texte X
  avis: Cite un modèle sans effet connu.
  effet: énorme
  """))
  #expect(card.relevance.count == 4)
  #expect(card.relevance.map(\.text).contains("Une autre section est ignorée.") == false)
  #expect(card.currentRelevance?.text == "Cite un modèle sans effet connu.")
  #expect(card.relevance[3].model == "modele-texte-x")
  #expect(card.relevance[3].effect == nil)
  let tie = try #require(entry("""
  # Pinceau
  type: skill
  ## Pertinence
  date: 2026-12-05
  auteur: A
  avis: Premier.
  ## Pertinence
  date: 2026-12-05
  auteur: B
  avis: Dernier du fichier.
  """))
  #expect(tie.currentRelevance?.text == "Dernier du fichier.")
}

@Test func `a key of another kind goes to unknown keys`() throws {
  let card = try #require(entry("""
  # Pinceau
  type: skill
  quota: 10 par jour
  connecteur: ardoise-mcp
  déclenchement: dessine
  """))
  #expect(card.details == .skill(trigger: "dessine", replacedBy: nil))
  #expect(card.unknownKeys == ["quota", "connecteur"])
}

@Test func `a model is read, and rejected without title, genre or arrival date`() throws {
  let model = try #require(CatalogModel.parse(markdown: modelMarkdown, id: "modele-texte-x"))
  #expect(model.id == "modele-texte-x")
  #expect(model.name == "Modèle Texte X")
  #expect(model.publisher == "Éditeur inventé")
  #expect(model.genre == .textCode)
  #expect(model.arrival == CatalogDay(iso: "2026-12-03"))
  #expect(model.change == "Tient un projet entier en mémoire de travail.")
  #expect(model.categories == [.steering, .development])
  #expect(model.tags == ["suivi", "planification"])
  #expect(model.link == URL(string: "https://exemple.example/annonce"))
  #expect(CatalogModel.parse(markdown: "genre: image\narrivée: 2026-12-03", id: "x") == nil)
  #expect(CatalogModel.parse(markdown: "# Modèle Image Y\ngenre: hologramme\narrivée: 2026-12-03", id: "x") == nil)
  #expect(CatalogModel.parse(markdown: "# Modèle Image Y\ngenre: image\narrivée: bientôt", id: "x") == nil)
  #expect(CatalogModel.parse(markdown: "# Modèle Image Y\ngenre: Vidéo\narrivée: 2026-12-03", id: "y")?.genre == .video)
}

@Test func `a relevance may cite an https source, and its author is free text even with a comma`() throws {
  let card = try #require(entry("""
  # Pinceau
  type: skill
  ## Pertinence
  date: 2026-12-04
  auteur: Claude, à valider
  source: https://exemple.example/essai
  avis: Avec une source.
  ## Pertinence
  date: 2026-12-05
  auteur: Le Rouage
  source: http://exemple.example/essai
  avis: Source non https.
  """))
  #expect(card.relevance.count == 2)
  #expect(card.relevance[0].author == "Claude, à valider")
  #expect(card.relevance[0].source == URL(string: "https://exemple.example/essai"))
  #expect(card.relevance[1].source == nil)
  #expect(card.unknownKeys.isEmpty)
  #expect(card.currentRelevance.map(CatalogText.signature) == "Selon Le Rouage, le 5 décembre 2026")
  #expect(CatalogText.signature(card.relevance[0]) == "Selon Claude, à valider, le 4 décembre 2026")
}

// MARK: Rôle, étapes conseillées, détection, pourquoi et « pas si »

@Test func `le rôle, les étapes conseillées et la détection se lisent en tête de fiche`() throws {
  let card = try #require(entry("""
  # Pinceau
  type: skill
  rôle: Maquette d’écran
  étapes conseillées: Développement/Design, marque, *, /, , marque
  détection: skill:pinceau, mcp:pinceau-mcp, figma, extension:pinceau
  """))
  #expect(card.role == "maquette-d-ecran")
  #expect(card.stages == [StageRef(playbook: "developpement", stage: "design"), StageRef(playbook: "marque"), .everywhere])
  #expect(card.detection == [ToolSignature(kind: .skill, name: "pinceau"), ToolSignature(kind: .mcp, name: "pinceau-mcp")])
  #expect(card.unknownKeys.isEmpty)
}

@Test func `sans ces clés, une fiche n’a ni rôle, ni étape conseillée, ni trace`() throws {
  let card = try #require(entry("# Pinceau\ntype: skill\nrôle:\nétapes conseillées: /"))
  #expect(card.role == nil)
  #expect(card.stages.isEmpty)
  #expect(card.detection.isEmpty)
  #expect(card.unknownKeys.isEmpty)
}

@Test func `la clé étapes d’un playbook reste son nombre d’étapes, à côté des étapes conseillées`() throws {
  let card = try #require(entry("# Rituel\ntype: playbook\nplaybook: rituel\nétapes: 5\nétapes conseillées: marque"))
  #expect(card.details == .playbook(playbook: "rituel", steps: 5))
  #expect(card.stages == [StageRef(playbook: "marque")])
  #expect(card.unknownKeys.isEmpty)
  let skill = try #require(entry("# Pinceau\ntype: skill\nétapes: 5\nétapes conseillées: marque"))
  #expect(skill.unknownKeys == ["étapes"])
}

@Test func `chaque pertinence peut dire pourquoi et pas si, et la fiche retient les plus récents`() throws {
  let card = try #require(entry("""
  # Pinceau
  type: skill

  ## Pertinence
  date: 2026-12-01
  auteur: Le Rouage
  avis: Ancien.
  pourquoi: Une ancienne raison.

  ## Pertinence
  date: 2026-12-04
  auteur: Claude, à valider
  avis: Récent.
  pourquoi: Tient les maquettes à jour.
  pas si: tu travailles seul.

  ## Pertinence
  date: 2026-12-05
  auteur: Le Rouage
  avis: Le plus récent, sans pourquoi.
  """))
  #expect(card.unknownKeys.isEmpty)
  #expect(card.relevance.map(\.why) == ["Une ancienne raison.", "Tient les maquettes à jour.", nil])
  #expect(card.relevance.map(\.notIf) == [nil, "tu travailles seul.", nil])
  #expect(card.currentRelevance?.text == "Le plus récent, sans pourquoi.")
  #expect(card.latestWhy?.text == "Récent.")
  #expect(card.latestWhy?.why == "Tient les maquettes à jour.")
  #expect(card.latestNotIf?.notIf == "tu travailles seul.")
  let bare = try #require(entry("# Pinceau\ntype: skill"))
  #expect(bare.latestWhy == nil)
  #expect(bare.latestNotIf == nil)
}
