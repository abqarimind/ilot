import Foundation
import Testing
@testable import IlotCore

@Suite("L’en-tête YAML des exports")
struct ExportYAMLTests {
  @Test func `une chaîne piégée se relit à l’identique`() {
    let tricky = "Marque : « la \"vraie\" » # pas un commentaire\nseconde ligne\\fin\tet tabulation"
    let header = ExportYAML.header([("name", .text("marque")), ("description", .text(tricky))])
    let read = Frontmatter.parse(header + "Corps\n")
    #expect(read.hasHeader)
    #expect(read.text("name") == "marque")
    #expect(read.text("description") == tricky)
    #expect(read.body == "Corps\n")
  }

  @Test func `chaque texte est entre guillemets doubles, échappé`() {
    #expect(ExportYAML.quoted("a: b") == "\"a: b\"")
    #expect(ExportYAML.quoted("dit \"oui\"") == "\"dit \\\"oui\\\"\"")
    #expect(ExportYAML.quoted("deux\nlignes") == "\"deux\\nlignes\"")
    #expect(ExportYAML.quoted("c:\\dossier") == "\"c:\\\\dossier\"")
    #expect(ExportYAML.quoted("bip\u{07}") == "\"bip\\u0007\"")
  }

  @Test func `listes, drapeaux et objets imbriqués s’écrivent en blocs`() {
    let header = ExportYAML.header([
      ("name", .text("marque-diagnostic")),
      ("disable-model-invocation", .flag(true)),
      ("skills", .list([.text("revue-de-marque"), .text("veille")])),
      ("aucune", .list([])),
      ("metadata", .map(["ilot": .map(["order": .number(2), "files": .list([.text("a.md")])])])),
    ])
    #expect(header == """
      ---
      name: "marque-diagnostic"
      disable-model-invocation: true
      skills:
        - "revue-de-marque"
        - "veille"
      aucune: []
      metadata:
        ilot:
          files:
            - "a.md"
          order: 2
      ---

      """)
    let read = Frontmatter.parse(header)
    #expect(read.list("skills") == ["revue-de-marque", "veille"])
    #expect(read.text("disable-model-invocation") == "true")
  }

  @Test func `une liste d’objets garde chaque objet sous son tiret`() {
    let value = ExportValue.list([.map(["label": .text("Validé"), "advances": .flag(true)]),
                                  .map(["label": .text("À corriger"), "advances": .flag(false)])])
    #expect(ExportYAML.header([("verdicts", value)]) == """
      ---
      verdicts:
        - advances: true
          label: "Validé"
        - advances: false
          label: "À corriger"
      ---

      """)
  }

  @Test func `la même valeur s’écrit en JSON, clés triées`() throws {
    let value = ExportValue.map(["b": .list([.text("x/y")]), "a": .flag(false), "c": .number(3)])
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    #expect(String(decoding: try encoder.encode(value), as: UTF8.self) == "{\"a\":false,\"b\":[\"x/y\"],\"c\":3}")
  }
}
