import Foundation
import Testing
@testable import IlotCore

@Suite("Les gestes animés : des agents qui réfléchissent, du travail qui passe")
struct AgentPatternFigureTests {
  @Test(arguments: AgentPattern.allCases)
  func `chaque dessin ne parle que de ses agents et de ses chemins`(pattern: AgentPattern) {
    let figure = AgentPatternFigure.figure(for: pattern)
    #expect(figure.pattern == pattern)
    let nodes = Set(figure.nodes.map(\.id)), tracks = Set(figure.tracks.map(\.id))
    for event in figure.events {
      switch event {
      case .think(let node, _, _): #expect(nodes.contains(node), "\(pattern) : \(node)")
      case .move(let track, _, _): #expect(tracks.contains(track), "\(pattern) : \(track)")
      case .decide: #expect(figure.diamond != nil)
      }
    }
    // Un tour dure entre deux et trois secondes et demie : assez pour se lire, assez court pour boucler.
    #expect(figure.duration > 2_000 && figure.duration < 3_500)
  }

  @Test(arguments: AgentPattern.allCases)
  func `au départ rien n’a travaillé ; à la fin tout a travaillé et rien ne bouge`(pattern: AgentPattern) {
    let figure = AgentPatternFigure.figure(for: pattern)
    let start = figure.frame(at: 0)
    #expect(start.lit.isEmpty && start.travelled.isEmpty && start.packets.isEmpty)
    let end = figure.restingFrame
    let workers = Set(figure.events.compactMap { if case .think(let node, _, _) = $0 { node } else { nil } })
    #expect(end.lit == workers)
    #expect(end.thinking.isEmpty && end.packets.isEmpty && !end.deciding)
  }

  @Test func `en chaîne, un seul agent réfléchit à la fois, puis le travail passe`() {
    let chain = AgentPatternFigure.figure(for: .chain)
    #expect(chain.frame(at: 200).thinking == ["a"])
    let moving = chain.frame(at: 680)
    #expect(moving.thinking.isEmpty && moving.packets.map(\.track) == ["ab"])
    #expect(moving.packets[0].progress > 0 && moving.packets[0].progress < 1)
    #expect(chain.frame(at: 1000).thinking == ["b"])
  }

  @Test func `en parallèle, trois grains partent ensemble et trois agents réfléchissent à la fois`() {
    let parallel = AgentPatternFigure.figure(for: .parallel)
    #expect(Set(parallel.frame(at: 500).packets.map(\.track)) == ["i1", "i2", "i3"])
    #expect(parallel.frame(at: 900).thinking == ["w1", "w2", "w3"])
    // Ils ne finissent pas ensemble.
    #expect(parallel.frame(at: 1300).thinking == ["w1", "w3"])
  }

  @Test func `l’aiguillage tourne, puis une seule voie est suivie`() {
    let route = AgentPatternFigure.figure(for: .route)
    #expect(route.frame(at: 900).deciding)
    #expect(route.restingFrame.decided)
    #expect(!route.restingFrame.travelled.contains("db"))
    #expect(route.tracks.first { $0.id == "db" }?.isAlternative == true)
  }

  @Test func `le grain part et arrive en douceur`() {
    #expect(AgentPatternFigure.ease(0) == 0 && AgentPatternFigure.ease(1) == 1)
    #expect(AgentPatternFigure.ease(0.1) < 0.1 && AgentPatternFigure.ease(0.9) > 0.9)
  }
}

@Suite("Les logos de l’affiche")
struct LogoShelfTests {
  @Test func `un logo se trouve par son slug, dans la base puis dans le paquet`() throws {
    let base = CompanyBase(root: try scratchFolder("logos-base"))
    let package = try scratchFolder("logos-paquet")
    let manager = FileManager.default
    try manager.createDirectory(at: base.logos, withIntermediateDirectories: true)
    try manager.createDirectory(at: package.appendingPathComponent("logos"), withIntermediateDirectories: true)
    try Data("<svg/>".utf8).write(to: base.logos.appendingPathComponent("fal-ai.svg"))
    try Data("png".utf8).write(to: package.appendingPathComponent("logos/opus-5-5.png"))
    try Data("png".utf8).write(to: package.appendingPathComponent("logos/fal-ai.png"))
    let shelf = LogoShelf(base: base, playbookFolder: package)
    #expect(shelf.file(for: "fal.ai")?.lastPathComponent == "fal-ai.svg")
    #expect(shelf.file(for: "Opus 5.5")?.lastPathComponent == "opus-5-5.png")
    #expect(shelf.file(for: "Canva") == nil)
  }

  @Test func `un nom court trouve le logo d’une fiche du catalogue, mot entier seulement`() throws {
    let folder = try scratchFolder("logos-proches")
    for file in ["canva-mcp.jpeg", "claude-opus-5-5.jpeg", "exa-mcp.jpeg", "figma-mcp-server.png", "notes.txt"] {
      try Data("x".utf8).write(to: folder.appendingPathComponent(file))
    }
    let shelf = LogoShelf(folders: [folder])
    #expect(shelf.file(for: "Canva")?.lastPathComponent == "canva-mcp.jpeg")
    #expect(shelf.file(for: "Opus 5.5")?.lastPathComponent == "claude-opus-5-5.jpeg")
    #expect(shelf.file(for: "Figma")?.lastPathComponent == "figma-mcp-server.png")
    // « Ex » est trop court, « Can » n’est pas un mot entier de « canva-mcp », « notes » n’est pas une image.
    #expect(shelf.file(for: "Ex") == nil)
    #expect(shelf.file(for: "Can") == nil)
    #expect(shelf.file(for: "notes") == nil)
  }

  @Test func `sans logo, des initiales`() {
    #expect(LogoShelf.initials("Nano Banana Pro") == "NB")
    #expect(LogoShelf.initials("fal.ai") == "FA")
    #expect(LogoShelf.initials("Canva") == "C")
    #expect(LogoShelf.initials("Opus 5.5") == "O")
  }
}
