import Foundation
import Testing
@testable import IlotCore

@Test func `the first useful paragraph skips headings, badges, code and boilerplate`() {
  let markdown = """
    ---
    title: CRM
    ---
    # Ruche CRM

    [![build](https://ci/badge.svg)](https://ci) ![logo](logo.png)

    <p align="center"><img src="logo.png"></p>

    This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

    ```bash
    npm install
    ```

    - point de liste
    - autre point

    | a | b |
    |---|---|

    Le **CRM** de l’agence : suivre chaque [prospect](https://x.fr)
    du premier message à la `signature`.

    Second paragraphe.
    """
  #expect(IntentReader.firstUsefulParagraph(markdown) == "Le CRM de l’agence : suivre chaque prospect du premier message à la signature.")
}

@Test func `nothing useful yields nil`() {
  #expect(IntentReader.firstUsefulParagraph("# Titre\n\n```\ncode\n```\n\nWIP") == nil)
  #expect(IntentReader.firstUsefulParagraph("") == nil)
}

@Test func `a long paragraph is clipped at a word under 300 characters`() throws {
  let words = Array(repeating: "intention", count: 60).joined(separator: " ")
  let text = try #require(IntentReader.firstUsefulParagraph(words))
  #expect(text.count <= 300)
  #expect(text.hasSuffix("intention…"))
}

@Test func `intent.md comes first, then CLAUDE.md, then README.md`() throws {
  let folder = FileManager.default.temporaryDirectory.appendingPathComponent("ilot-intent-\(UUID().uuidString)")
  try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: folder) }
  #expect(IntentReader.proposal(inFolder: folder) == nil)
  try Data("# Projet\n\nUn site vitrine pour présenter l’offre du client.".utf8)
    .write(to: folder.appendingPathComponent("README.md"))
  #expect(IntentReader.proposal(inFolder: folder)
          == IntentProposal(text: "Un site vitrine pour présenter l’offre du client.", source: "README.md"))
  // Un CLAUDE.md sans paragraphe utile laisse la main au suivant.
  try Data("# CLAUDE.md\n\nThis file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.".utf8)
    .write(to: folder.appendingPathComponent("CLAUDE.md"))
  #expect(IntentReader.proposal(inFolder: folder)?.source == "README.md")
  try Data("Livrer la refonte avant le salon de mars.".utf8).write(to: folder.appendingPathComponent("intent.md"))
  #expect(IntentReader.proposal(inFolder: folder)
          == IntentProposal(text: "Livrer la refonte avant le salon de mars.", source: "intent.md"))
}

@Test func `paragraphs about the file or addressed to the agent are skipped, quotes keep their text`() {
  let markdown = """
    Ce fichier est chargé automatiquement par Claude Code au démarrage de chaque session.
    > Il fige le contexte.

    Tu opères sur un vault Obsidian organisé selon un wiki.

    > Une plateforme pédagogique pour les professeurs
    > et leurs élèves.
    """
  #expect(IntentReader.firstUsefulParagraph(markdown) == "Une plateforme pédagogique pour les professeurs et leurs élèves.")
}
