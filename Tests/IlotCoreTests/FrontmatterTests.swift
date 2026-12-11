import Foundation
import Testing
@testable import IlotCore

@Suite("L’en-tête d’un AGENTS.md ou d’un SKILL.md")
struct FrontmatterTests {
  @Test func `des clés simples, avec ou sans guillemets, puis le corps`() {
    let text = """
    ---
    name: revue-de-marque
    title: "Directrice artistique"
    description: 'Relit une pièce : l’écart à la marque, et pourquoi.'
    version: 1.0.0
    ---
    # Revue de marque

    Lis d’abord BRAND_OS.md.
    """
    let header = Frontmatter.parse(text)
    #expect(header.hasHeader)
    #expect(header.text("name") == "revue-de-marque")
    #expect(header.text("title") == "Directrice artistique")
    #expect(header.text("description") == "Relit une pièce : l’écart à la marque, et pourquoi.")
    #expect(header.text("version") == "1.0.0")
    #expect(header.body == "# Revue de marque\n\nLis d’abord BRAND_OS.md.")
  }

  @Test func `les guillemets échappés se lisent`() {
    let header = Frontmatter.parse("---\na: \"dit \\\"non\\\"\"\nb: 'l''atelier'\nc: \"ouvert\n---\n")
    #expect(header.text("a") == "dit \"non\"")
    #expect(header.text("b") == "l'atelier")
    // Un guillemet jamais fermé reste tel quel.
    #expect(header.text("c") == "\"ouvert")
  }

  @Test func `une liste en ligne`() {
    let header = Frontmatter.parse("---\nskills: [revue-de-marque, \"crash-test\", 'charte' ]\nvide: []\n---\n")
    #expect(header.list("skills") == ["revue-de-marque", "crash-test", "charte"])
    #expect(header.fields["vide"] == .list([]))
    #expect(header.list("vide").isEmpty)
  }

  @Test func `une liste en tirets sous une clé`() {
    let text = """
    ---
    skills:
      - revue-de-marque
      - "crash-test"
    - charte
    name: directrice-artistique
    ---
    """
    let header = Frontmatter.parse(text)
    #expect(header.list("skills") == ["revue-de-marque", "crash-test", "charte"])
    #expect(header.text("name") == "directrice-artistique")
  }

  @Test func `null, tilde et valeur vide ne donnent rien`() {
    let header = Frontmatter.parse("---\na: null\nb: ~\nc:\nd: Null\n---\n")
    #expect(header.fields["a"] == .null && header.fields["b"] == .null && header.fields["c"] == .null)
    #expect(header.fields["d"] == .null)
    #expect(header.text("a") == nil && header.list("c").isEmpty)
    #expect(header.text("absente") == nil && header.list("absente").isEmpty)
  }

  @Test func `une valeur texte se lit aussi comme une liste à virgules`() {
    let header = Frontmatter.parse("---\nskills: revue-de-marque, charte\nseule: revue\n---\n")
    #expect(header.list("skills") == ["revue-de-marque", "charte"])
    #expect(header.list("seule") == ["revue"])
    #expect(Frontmatter.parse("---\nl: [a, b]\n---\n").text("l") == "a, b")
  }

  @Test func `sans en-tête, tout le texte est le corps`() {
    let plain = Frontmatter.parse("# Titre\n\nname: pas une clé\n")
    #expect(!plain.hasHeader && plain.fields.isEmpty)
    #expect(plain.body == "# Titre\n\nname: pas une clé\n")
    // Un en-tête jamais fermé n’en est pas un.
    let open = Frontmatter.parse("---\nname: x\n# Titre\n")
    #expect(!open.hasHeader && open.fields.isEmpty && open.body == "---\nname: x\n# Titre\n")
    #expect(Frontmatter.parse("").body == "" && Frontmatter.parse("").fields.isEmpty)
    // « --- » ailleurs qu’en première ligne : un trait de séparation du Markdown.
    #expect(!Frontmatter.parse("\n---\nname: x\n---\n").hasHeader)
  }

  @Test func `un objet imbriqué est gardé en texte brut, sans gêner la suite`() {
    let text = """
    ---
    name: revue
    metadata:
      auteur: Atelier Démo
      niveaux:
        - un
    license: MIT
    ---
    corps
    """
    let header = Frontmatter.parse(text)
    #expect(header.text("metadata") == "auteur: Atelier Démo\nniveaux:\n  - un")
    #expect(header.text("license") == "MIT")
    #expect(header.text("name") == "revue")
    #expect(header.body == "corps")
  }

  @Test func `les blocs littéraux et repliés`() {
    let text = """
    ---
    description: |
      Première ligne.
      Deuxième ligne.
    resume: >-
      Une phrase
      sur deux lignes.
    name: revue
    ---
    """
    let header = Frontmatter.parse(text)
    #expect(header.text("description") == "Première ligne.\nDeuxième ligne.")
    #expect(header.text("resume") == "Une phrase sur deux lignes.")
    #expect(header.text("name") == "revue")
  }

  @Test func `un deux-points dans la valeur, une adresse, un commentaire, une ligne sans clé`() {
    let text = """
    ---
    # un commentaire
    description: Quand : avant la livraison.
    homepage: https://exemple.test/revue
    une ligne sans clé
    : sans nom
      - tiret orphelin
    name: revue
    ---
    """
    let header = Frontmatter.parse(text)
    #expect(header.text("description") == "Quand : avant la livraison.")
    #expect(header.text("homepage") == "https://exemple.test/revue")
    #expect(header.text("name") == "revue")
    #expect(header.fields.count == 3)
  }

  @Test func `fins de ligne Windows, marque d’ordre et clé répétée`() {
    let header = Frontmatter.parse("\u{FEFF}---\r\nname: a\r\nname: b\r\n---\r\ncorps\r\nsuite")
    #expect(header.hasHeader)
    #expect(header.text("name") == "b")
    #expect(header.body == "corps\nsuite")
  }

  @Test func `la fin d’en-tête peut s’écrire avec trois points, et le corps peut contenir des traits`() {
    let header = Frontmatter.parse("---\nname: a\n...\nTexte\n---\nencore\n")
    #expect(header.text("name") == "a")
    #expect(header.body == "Texte\n---\nencore\n")
  }
}
