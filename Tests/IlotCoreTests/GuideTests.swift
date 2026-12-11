import Foundation
import Testing
@testable import IlotCore

@Test func `every guide is listed once, in reading order, starting with the first steps`() {
  let ids = Guide.all.map(\.id)
  #expect(ids == GuideID.allCases)
  #expect(Set(ids).count == ids.count)
  #expect(Guide.all.first?.id == .start)
  #expect(Guide.guide(.playbooks).id == .playbooks)
}

@Test func `each guide has a title, a symbol, a summary and something to read`() {
  for guide in Guide.all {
    #expect(!guide.title.isEmpty)
    #expect(!guide.symbol.isEmpty)
    #expect(!guide.summary.isEmpty)
    #expect(guide.blocks.count >= 4, "\(guide.id) est trop court")
    let illustrated = guide.blocks.contains { block in
      switch block {
      case .figure, .example: true
      default: false
      }
    }
    #expect(illustrated, "\(guide.id) n’a ni schéma ni exemple")
  }
}

@Test func `guides follow one another, the last one has no next`() {
  #expect(Guide.guide(.start).next == .island)
  #expect(Guide.guide(.island).next == .playbooks)
  #expect(Guide.all.last?.next == nil)
  #expect(Guide.guide(.playbooks).position == 3)
}

@Test func `French text uses typographic apostrophes and narrow spaces before units`() {
  for guide in Guide.all {
    for text in guide.texts {
      #expect(!text.contains("'"), "apostrophe droite dans \(guide.id) : \(text)")
      #expect(!text.contains(" min"), "espace normale avant « min » dans \(guide.id) : \(text)")
      #expect(!text.contains("  "), "double espace dans \(guide.id) : \(text)")
    }
  }
  let shared = [GuideText.allGuides, GuideText.indexTitle, GuideText.indexLead, GuideText.indexSection, GuideText.next,
                GuideText.tip, GuideText.copyExample, GuideText.whatIsAPlaybook, GuideText.anatomyLoop,
                GuideText.islandRest, GuideText.islandWaiting, GuideText.working]
    + GuideText.overview.flatMap { [$0.title, $0.detail] }
    + GuideText.anatomy.flatMap { [$0.title, $0.detail] }
    + GuideSamples.brief.flatMap { [$0.label, $0.text] }
    + [GuideSamples.waitingProject, GuideSamples.waitingSubtitle]
  for text in shared {
    #expect(!text.isEmpty)
    #expect(!text.contains("'"), "apostrophe droite : \(text)")
  }
  #expect(GuideText.indexDetail(Guide.all).contains("\u{202F}min"))
  for figure in GuideFigure.allCases {
    #expect(!figure.accessibilityLabel.contains("'"))
    #expect(!figure.accessibilityLabel.isEmpty)
  }
}

@Test func `reading time is in whole minutes, at least one`() {
  for guide in Guide.all {
    #expect(guide.readingMinutes >= 1)
    #expect(guide.readingMinutes <= 5, "\(guide.id) est trop long pour un guide")
  }
  #expect(GuideText.readingTime(minutes: 2) == "2\u{202F}min de lecture")
}

@Test func `every Markdown example in a guide is a playbook Îlot can read`() {
  var examples = 0
  for guide in Guide.all {
    for block in guide.blocks {
      // Les fichiers des décisions, des leçons et des rapports ne sont pas des playbooks : ils ont leur propre test.
      guard case .example(let title, let markdown) = block, !title.hasPrefix("decisions/"), !title.hasPrefix("lecons/"),
            !title.hasPrefix("rapports/")
      else { continue }
      examples += 1
      let playbook = Playbook.parse(markdown: markdown, id: "exemple")
      #expect(playbook != nil, "l’exemple de \(guide.id) ne se lit pas")
      #expect(playbook?.stages.first?.artifacts.isEmpty == false)
      #expect(playbook?.stages.first?.exit.isEmpty == false)
      #expect(playbook?.stages.first?.prompt.isEmpty == false)
    }
  }
  #expect(examples >= 1)
}

@Test func `links point to a guide that exists, never to the guide itself`() {
  for guide in Guide.all {
    for block in guide.blocks {
      guard case .link(let link) = block else { continue }
      #expect(!link.title.isEmpty)
      if case .guide(let target) = link { #expect(target != guide.id) }
    }
  }
}

@Test func `the playbooks guide shows the stages of the built-in playbook`() {
  let blocks = Guide.guide(.playbooks).blocks
  #expect(blocks.contains(.figure(.stageList)))
  #expect(GuideSamples.playbook == Playbook.development)
}

@Test func `the detection sample leads Îlot to propose the next stage`() {
  let guess = PlaybookDetector.guess(files: Set(GuideSamples.detectionFiles.map(\.name)), playbooks: Playbook.defaults)
  #expect(guess?.playbook == GuideSamples.playbook.id)
  #expect(guess?.stage == GuideSamples.proposedStage.id)
  // Le fichier rangé dans un sous-dossier est bien dans un dossier que l’app regarde.
  for file in GuideSamples.detectionFiles {
    if let folder = file.folder { #expect(PlaybookDetector.folders.contains(folder)) }
  }
}

@Test func `the gate sample is a real stage of the built-in playbook`() {
  #expect(GuideSamples.playbook.stage(GuideSamples.gateStage.id) == GuideSamples.gateStage)
  #expect(GuideSamples.playbook.stage(after: GuideSamples.gateStage.id) != nil)
}

@Test func `the sharing guide reads its English package example and names the real install button`() throws {
  let playbook = try #require(Playbook.parse(markdown: Guide.packageExample, id: "podcast"))
  #expect(playbook.version == "1.2.0")
  #expect(playbook.authors == ["La Ruche"])
  #expect(playbook.connectors.map(\.name) == ["Notion MCP"])
  #expect(playbook.connectors.first?.access == .write)
  #expect(playbook.stages.first?.role == "producteur")
  #expect(playbook.stages.first?.tools.map(\.name) == ["Notion MCP"])
  #expect(playbook.stages.map(\.artifacts.first) == ["conducteur.md", "montage.md"])
  let texts = Guide.guide(.sharing).texts.joined(separator: " ")
  #expect(texts.contains("« \(PackageText.choosePackage) »"))
  #expect(Guide.guide(.writing).blocks.contains(.link(.guide(.sharing))))
}

@Test func `the sharing guide names the real update and copy buttons`() {
  let texts = Guide.guide(.sharing).texts.joined(separator: " ")
  for button in [PackageText.updateAction, PackageText.showBoth, PackageText.copyToClaude] {
    #expect(texts.contains("« \(button) »"), "le guide ne cite pas « \(button) »")
  }
}

@Test func `the sharing guide explains the three exports, with the real menu, in under five minutes`() {
  let guide = Guide.guide(.sharing)
  let texts = guide.texts.joined(separator: " ")
  #expect(texts.contains("« \(ExportText.menu) »"))
  for format in PlaybookExportFormat.allCases {
    let choice = ExportText.choice(format).replacingOccurrences(of: "…", with: "")
    #expect(texts.contains(choice), "le guide ne cite pas « \(choice) »")
  }
  #expect(texts.contains("claude --plugin-dir"))
  #expect(guide.readingMinutes <= 5)
}

@Test func `the base guide shows a real decisions file and names the real buttons of the Base pane`() throws {
  let guide = Guide.guide(.base)
  let example = try #require(guide.blocks.compactMap { block -> (String, String)? in
    if case .example(let title, let markdown) = block { (title, markdown) } else { nil }
  }.first)
  #expect(example.0 == "decisions/2026-12.md")
  #expect(example.1 == Guide.decisionExample)
  #expect(example.1.hasPrefix("# Décisions de décembre 2026\n\n## "))
  #expect(example.1.contains("Motif : "))
  let texts = guide.texts.joined(separator: " ")
  for button in [BaseText.createInDocuments, BaseText.moveAction] {
    #expect(texts.contains("« \(button) »"), "le guide ne cite pas « \(button) »")
  }
  for word in ["commit", "revenir en arrière", "pousse"] {
    #expect(texts.contains(word), "le guide ne parle pas de \(word)")
  }
  #expect(guide.blocks.contains(.link(.settings(.base))))
  #expect(Guide.guide(.base).next == .loops)
}

@Test func `the loops guide explains the rhythm, the lesson and the five states, with a real lessons file`() throws {
  let guide = Guide.guide(.loops)
  #expect(guide.title == "Tes boucles")
  #expect(Guide.all.last?.id == .loops)
  let examples = guide.blocks.compactMap { block -> (String, String)? in
    if case .example(let title, let markdown) = block { (title, markdown) } else { nil }
  }
  let lessons = try #require(examples.first { $0.0 == "lecons/2026-12.md" })
  #expect(lessons.1 == Guide.lessonExample)
  #expect(lessons.1.hasPrefix("# Leçons de décembre 2026\n\n## "))
  #expect(lessons.1.contains("Ce que je retiens : "))
  let header = try #require(examples.first { $0.0 == "Lettre du jeudi.md" })
  #expect(Playbook.parse(markdown: header.1, id: "lettre")?.rhythm == .weekly(weekday: 5))
  let texts = guide.texts.joined(separator: " ")
  for state in LoopHealth.State.allCases {
    #expect(texts.contains(state.label), "le guide n’explique pas « \(state.label) »")
  }
  for button in [PlaybookText.newCycle, LessonText.record, LessonText.nothing, LessonText.question] {
    #expect(texts.contains("« \(button) »"), "le guide ne cite pas « \(button) »")
  }
  #expect(guide.blocks.contains(.link(.settings(.base))))
  #expect(guide.blocks.contains(.link(.projects)))
}

@Test func `the loops guide explains what waits for you and the morning report, with a real report file`() throws {
  let guide = Guide.guide(.loops)
  let texts = guide.texts.joined(separator: " ")
  for title in [AttentionText.title, ReportText.title] {
    #expect(texts.contains("« \(title) »"), "le guide ne présente pas « \(title) »")
  }
  for word in ["depuis", "trois lignes", "rapports/", "Reprendre", "Ouvrir la fiche"] {
    #expect(texts.contains(word), "le guide ne parle pas de \(word)")
  }
  let report = try #require(guide.blocks.compactMap { block -> (String, String)? in
    if case .example(let title, let markdown) = block { (title, markdown) } else { nil }
  }.first { $0.0.hasPrefix("rapports/") })
  #expect(report.0 == "rapports/2026-12-10.md")
  #expect(report.1 == Guide.reportExample)
  #expect(report.1.hasPrefix("# Rapport du matin du 10 décembre 2026\n\n## "))
  #expect(guide.blocks.contains(.link(.today)))
  #expect(guide.readingMinutes <= 5)
}

