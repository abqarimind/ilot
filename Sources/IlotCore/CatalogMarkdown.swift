import Foundation

// Lecture des fiches et des modèles du catalogue. Le format est volontairement tolérant : une clé s’écrit avec ou
// sans accents ni majuscules, une valeur inconnue devient « non précisé », une clé inconnue est mise de côté.
//
// ```
// # Ardoise MCP
// type: connecteur
// résumé: Lit et met à jour les tableaux de suivi
//   depuis une session.          (seule une ligne indentée continue la valeur)
//
// ## Pertinence
// date: 2026-12-01
// auteur: Le Rouage
// avis: Utile dès qu’un projet a plus de trois personnes.
// ```

public extension CatalogEntry {
  /// Les clés communes à toutes les fiches, en slug.
  private static let commonKeys: Set<String> = [
    "type", "categorie", "resume", "lien", "prix", "montant", "releve", "balises", "editeur", "editeur-nom",
    "open-source", "licence", "statut", "sensibilite", "verifie", "role", "etapes-conseillees", "detection",
  ]

  /// Les clés propres à chaque type, en slug.
  private static func detailKeys(_ kind: CatalogKind) -> Set<String> {
    switch kind {
    case .skill: ["declenchement", "remplace-par"]
    case .connector: ["acces", "hebergement", "compte", "quota"]
    case .plugin: ["contenu"]
    case .software: ["connecteur", "offre-gratuite"]
    case .playbook: ["playbook", "etapes"]
    }
  }

  private static let relevanceKeys: Set<String> = [
    "date", "auteur", "modele", "effet", "avis", "source", "pourquoi", "pas-si",
  ]

  /// Lit une fiche ; `nil` sans titre ou sans type connu.
  static func parse(markdown: String, id: String, origin: Origin) -> CatalogEntry? {
    let record = CatalogRecord(markdown: markdown)
    guard let name = record.title, let kind = record.value("type").flatMap(CatalogKind.init(text:)) else { return nil }
    let known = commonKeys.union(detailKeys(kind))
    var unknown = record.fields.filter { !known.contains($0.key) }.map(\.rawKey)

    var relevance: [RelevanceLine] = []
    for section in record.sections where Playbook.slug(section.name) == "pertinence" {
      unknown += section.fields.filter { !relevanceKeys.contains($0.key) }.map(\.rawKey)
      let values = CatalogRecord.values(section.fields)
      guard let date = values["date"].flatMap(CatalogDay.init(iso:)),
            let author = values["auteur"], let text = values["avis"] else { continue }
      let model = values["modele"].map(Playbook.slug).flatMap { $0.isEmpty ? nil : $0 }
      relevance.append(RelevanceLine(date: date, author: author, model: model,
                                     effect: values["effet"].flatMap(RelevanceEffect.init(text:)), text: text,
                                     source: values["source"].flatMap(secureLink), why: values["pourquoi"],
                                     notIf: values["pas-si"]))
    }

    let value = record.value
    return CatalogEntry(
      id: id, name: name, summary: value("resume") ?? "", kind: kind,
      category: value("categorie").flatMap(CatalogCategory.init(text:)),
      link: value("lien").flatMap(secureLink),
      price: value("prix").flatMap(CatalogPrice.init(text:)),
      amount: value("montant"),
      amountDate: value("releve").flatMap(CatalogDay.init(iso:)),
      tags: tagList(value("balises")),
      publisher: value("editeur").flatMap(CatalogPublisher.init(text:)),
      publisherName: value("editeur-nom"),
      openSource: value("open-source").flatMap(yesNo),
      license: value("licence"),
      status: value("statut").flatMap(CatalogStatus.init(text:)) ?? .toTry,
      sensitivity: value("sensibilite").flatMap(ModelSensitivity.init(text:)),
      verified: value("verifie").flatMap(CatalogDay.init(iso:)),
      details: details(kind, value),
      role: value("role").map(Playbook.slug).flatMap { $0.isEmpty ? nil : $0 },
      stages: distinct(list(value("etapes-conseillees")).compactMap(StageRef.init(text:))),
      detection: distinct(list(value("detection")).compactMap(ToolSignature.init(text:))),
      relevance: relevance, origin: origin, unknownKeys: distinct(unknown))
  }

  private static func details(_ kind: CatalogKind, _ value: (String) -> String?) -> CatalogDetails {
    switch kind {
    case .skill:
      .skill(trigger: value("declenchement"), replacedBy: value("remplace-par"))
    case .connector:
      .connector(access: value("acces").flatMap(ToolAccess.init(text:)),
                 hosting: value("hebergement").flatMap(Hosting.init(text:)),
                 account: value("compte").flatMap(yesNo), quota: value("quota"))
    case .plugin:
      .plugin(contents: value("contenu"))
    case .software:
      .software(connector: value("connecteur"), freeTier: value("offre-gratuite"))
    case .playbook:
      .playbook(playbook: value("playbook"), steps: value("etapes").flatMap { Int($0) })
    }
  }
}

public extension CatalogModel {
  /// Lit un modèle ; `nil` sans titre, sans genre connu ou sans date d’arrivée valide.
  static func parse(markdown: String, id: String) -> CatalogModel? {
    let record = CatalogRecord(markdown: markdown)
    let value = record.value
    guard let name = record.title,
          let genre = value("genre").flatMap(ModelGenre.init(text:)),
          let arrival = value("arrivee").flatMap(CatalogDay.init(iso:)) else { return nil }
    let categories = list(value("domaines")).compactMap(CatalogCategory.init(text:))
    return CatalogModel(id: id, name: name, publisher: value("editeur") ?? "", genre: genre, arrival: arrival,
                        change: value("changement") ?? "", categories: distinct(categories),
                        tags: tagList(value("balises")), link: value("lien").flatMap(secureLink))
  }
}

// MARK: Lecteur commun

/// Un fichier découpé en titre, clés de tête et sections. Ne décide rien du sens des clés.
private struct CatalogRecord {
  struct Field {
    /// La clé en slug (« éditeur nom » → « editeur-nom »).
    var key: String
    /// La clé telle qu’écrite.
    var rawKey: String
    var value: String
  }

  var title: String?
  var fields: [Field] = []
  var sections: [(name: String, fields: [Field])] = []

  init(markdown: String) {
    // Où va la ligne suivante : les clés de tête, ou la dernière section ouverte.
    var inSection = false
    var hasCurrent = false

    func append(_ field: Field) {
      if inSection { sections[sections.count - 1].fields.append(field) } else { fields.append(field) }
      hasCurrent = true
    }

    func continueValue(_ text: String) {
      if inSection {
        let last = sections[sections.count - 1].fields.count - 1
        sections[sections.count - 1].fields[last].value += "\n" + text
      } else {
        fields[fields.count - 1].value += "\n" + text
      }
    }

    for raw in markdown.components(separatedBy: .newlines) {
      let line = raw.trimmingCharacters(in: .whitespaces)
      if line.isEmpty { continue }
      if raw.first == " " || raw.first == "\t" {
        // Seule une ligne indentée continue la valeur en cours.
        if hasCurrent { continueValue(line) }
      } else if line.hasPrefix("## ") {
        sections.append((name: String(line.dropFirst(3)).trimmingCharacters(in: .whitespaces), fields: []))
        inSection = true
        hasCurrent = false
      } else if line.hasPrefix("# ") {
        if title == nil {
          let text = String(line.dropFirst(2)).trimmingCharacters(in: .whitespaces)
          title = text.isEmpty ? nil : text
        }
        hasCurrent = false
      } else if let field = Self.field(line) {
        append(field)
      } else {
        // Une ligne libre n’appartient à aucune clé, et la valeur précédente s’arrête là.
        hasCurrent = false
      }
    }
  }

  /// « clé: valeur » : une clé non vide, puis deux-points suivis d’une espace ou de la fin de ligne (ce qui écarte
  /// « https://… »).
  private static func field(_ line: String) -> Field? {
    guard let colon = line.firstIndex(of: ":") else { return nil }
    let after = line.index(after: colon)
    guard after == line.endIndex || line[after].isWhitespace else { return nil }
    let rawKey = line[..<colon].trimmingCharacters(in: .whitespaces)
    let key = Playbook.slug(rawKey)
    guard !key.isEmpty else { return nil }
    return Field(key: key, rawKey: rawKey, value: line[after...].trimmingCharacters(in: .whitespaces))
  }

  /// Les valeurs non vides par clé ; une clé répétée garde la dernière.
  static func values(_ fields: [Field]) -> [String: String] {
    var values: [String: String] = [:]
    for field in fields {
      let value = field.value.trimmingCharacters(in: .whitespacesAndNewlines)
      values[field.key] = value.isEmpty ? nil : value
    }
    return values
  }

  /// La valeur d’une clé de tête, `nil` si elle est absente ou vide.
  func value(_ key: String) -> String? {
    Self.values(fields.filter { $0.key == key })[key]
  }
}

/// Un lien gardé seulement en https, avec un hôte.
private func secureLink(_ text: String) -> URL? {
  guard let url = URL(string: text), url.scheme?.lowercased() == "https", url.host?.isEmpty == false else { return nil }
  return url
}

private func yesNo(_ text: String) -> Bool? {
  switch Playbook.slug(text) {
  case "oui": true
  case "non": false
  default: nil
  }
}

/// Une liste séparée par des virgules, sans éléments vides.
private func list(_ text: String?) -> [String] {
  (text ?? "").split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
}

/// Des balises en slug, sans vide ni doublon, dans l’ordre du fichier.
private func tagList(_ text: String?) -> [String] {
  distinct(list(text).map(Playbook.slug).filter { !$0.isEmpty })
}

private func distinct<T: Hashable>(_ items: [T]) -> [T] {
  var seen: Set<T> = []
  return items.filter { seen.insert($0).inserted }
}
