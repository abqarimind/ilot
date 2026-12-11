import Foundation
import Testing
@testable import IlotCore

/// Le mur de classement : le classement de la personne, ce que donne chaque geste, et où se pose chaque tuile.
struct CatalogBoardTests {
  private let ids = ["ardoise", "balise", "compas", "phare", "pinceau", "quai"]

  private func board(_ tiers: [CatalogTier: [String]] = [:]) -> CatalogBoard {
    CatalogBoard(ids: ids, ranking: CatalogRanking(tiers: tiers))
  }

  // MARK: Le classement

  @Test func everythingStartsInTheTrayInCatalogueOrder() {
    #expect(board().ids(in: .tray) == ids)
    #expect(board().pending == 6)
    #expect(board().zone(of: "phare") == .tray)
    #expect(board().zone(of: "inconnu") == nil)
  }

  @Test func placingPutsAToolInABandAtARank() {
    var ranking = CatalogRanking()
    ranking.place("phare", in: .want)
    ranking.place("quai", in: .want, at: 0)
    ranking.place("balise", in: .want, at: 99)
    #expect(ranking.ids(in: .want) == ["quai", "phare", "balise"])
    ranking.place("phare", in: .meh)
    #expect(ranking.ids(in: .want) == ["quai", "balise"])
    #expect(ranking.tier(of: "phare") == .meh)
    ranking.place("phare", in: nil)
    #expect(ranking.tier(of: "phare") == nil)
  }

  @Test func aToolTheCatalogueForgotKeepsItsRankButIsNotShown() {
    let old = board([.want: ["ardoise", "retiré", "phare"]])
    #expect(old.ids(in: .tier(.want)) == ["ardoise", "phare"])
    let next = old.placing("quai", in: .tier(.want), at: 1)
    #expect(next.ids(in: .want) == ["ardoise", "retiré", "quai", "phare"])
  }

  @Test func droppingBackInTheTrayUnranks() {
    let next = board([.useful: ["phare"]]).placing("phare", in: .tray, at: 0)
    #expect(next.tier(of: "phare") == nil)
  }

  // MARK: ⇧ + flèches

  @Test func shiftDownGoesToTheHeadOfTheBandBelowAndShiftUpToTheTailAbove() throws {
    let start = board([.want: ["ardoise", "balise"], .useful: ["compas", "phare"]])
    let down = try #require(start.movingZone("ardoise", by: 1))
    #expect(down.ids(in: .useful) == ["ardoise", "compas", "phare"])
    let up = try #require(start.movingZone("phare", by: -1))
    #expect(up.ids(in: .want) == ["ardoise", "balise", "phare"])
  }

  @Test func fromTheTrayAToolJoinsTheEndOfTheFirstBand() throws {
    let next = try #require(board([.want: ["ardoise"]]).movingZone("quai", by: 1))
    #expect(next.ids(in: .want) == ["ardoise", "quai"])
  }

  @Test func theWallHasEnds() {
    let start = board([.meh: ["quai"], .want: ["ardoise"]])
    #expect(start.movingZone("quai", by: 1) == nil)
    #expect(start.movingZone("balise", by: -1) == nil)
    #expect(start.movingZone("ardoise", by: -1)?.tier(of: "ardoise") == .some(nil))
  }

  @Test func shiftLeftAndRightChangeTheRankInsideABand() throws {
    let start = board([.want: ["ardoise", "balise", "compas"]])
    #expect(try #require(start.movingRank("balise", by: -1)).ids(in: .want) == ["balise", "ardoise", "compas"])
    #expect(try #require(start.movingRank("balise", by: 1)).ids(in: .want) == ["ardoise", "compas", "balise"])
    #expect(start.movingRank("ardoise", by: -1) == nil)
    #expect(start.movingRank("compas", by: 1) == nil)
    #expect(start.movingRank("quai", by: 1) == nil)
  }

  @Test func walkingAndWhatToSelectNext() {
    let start = board([.want: ["ardoise", "balise"]])
    #expect(start.sibling(of: "ardoise", by: 1) == "balise")
    #expect(start.sibling(of: "balise", by: 1) == nil)
    #expect(start.sibling(of: "phare", by: -1) == "compas")
    #expect(start.nextPending(after: "compas") == "phare")
    #expect(start.nextPending(after: "quai") == "pinceau")
    #expect(board([.want: ["ardoise", "balise", "compas", "phare", "pinceau"]]).nextPending(after: "quai") == nil)
  }

  // MARK: Le fichier

  @Test func theFileRoundTripsAndReadsWithTolerance() throws {
    var ranking = CatalogRanking(tiers: [.want: ["phare", "quai"], .meh: ["balise"]])
    ranking.setReason(.client, for: "phare")
    let data = try JSONEncoder().encode(ranking)
    #expect(try JSONDecoder().decode(CatalogRanking.self, from: data) == ranking)

    let loose = #"{ "bandes": { "want": ["phare", "phare"], "plus-tard": ["x"], "meh": ["phare", "quai"] }, "raisons": { "phare": "client", "quai": "inconnue" }, "autre": 3 }"#
    let read = try JSONDecoder().decode(CatalogRanking.self, from: Data(loose.utf8))
    #expect(read.ids(in: .want) == ["phare"])
    #expect(read.ids(in: .meh) == ["quai"])
    #expect(read.reasons == ["phare": .client])
  }

  @Test func anUnreadableFileIsSetAsideNeverOverwritten() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let url = folder.appendingPathComponent("catalogue-tri.json")
    #expect(CatalogRanking.load(from: url).isEmpty)
    try Data("pas du json".utf8).write(to: url)
    #expect(CatalogRanking.load(from: url).isEmpty)
    #expect(!FileManager.default.fileExists(atPath: url.path))
    #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).count == 1)
    var ranking = CatalogRanking()
    ranking.place("phare", in: .useful)
    try ranking.save(to: url)
    #expect(CatalogRanking.load(from: url) == ranking)
  }

  // MARK: « +N »

  @Test func aCrowdedZoneShowsOneRowAndTheRestWaitBehindPlusN() {
    // 300 de large : trois par rangée dans « à classer ». Six à classer → deux montrés, « +4 ».
    let crowded = CatalogBoardLayout.board(ids: ids, ranking: CatalogRanking(), width: 300)
    #expect(crowded.ids(in: .tray) == ["ardoise", "balise"])
    #expect(crowded.pending == 6)
    #expect(crowded.hidden(in: .tray) == 4)
    let layout = CatalogBoardLayout(board: crowded, width: 300)
    #expect(layout.frames["compas"] == nil)
    let more = layout.moreFrames[.tray]!
    #expect(abs(more.minX - layout.frames["balise"]!.maxX - CatalogBoardLayout.Metrics.gapX) < 0.001)
    #expect(more.minY == layout.frames["balise"]!.minY)
    #expect(CatalogBoardLayout.board(ids: Array(ids.prefix(3)), ranking: CatalogRanking(), width: 300).limits.isEmpty)
  }

  @Test func whenAPlaceFreesUpTheNextOneArrives() {
    var ranking = CatalogRanking()
    ranking.place("ardoise", in: .want)
    let next = CatalogBoard(ids: ids, ranking: ranking, limits: [.tray: 2])
    #expect(next.ids(in: .tray) == ["balise", "compas"])
    #expect(next.hidden(in: .tray) == 3)
    #expect(next.sibling(of: "compas", by: 1) == nil)
    #expect(CatalogBoardLayout(board: board(), width: 300).moreFrames.isEmpty)
  }

  @Test func aFullBandFoldsTooAndADropNeverHidesUnderPlusN() {
    // 300 de large : deux par rangée dans une bande. Quatre outils → un montré, « +3 ».
    let ranking = CatalogRanking(tiers: [.want: ["ardoise", "balise", "compas", "phare"]])
    let folded = CatalogBoardLayout.board(ids: ids, ranking: ranking, width: 300)
    #expect(folded.ids(in: .tier(.want)) == ["ardoise"])
    #expect(folded.hidden(in: .tier(.want)) == 3)
    // Posé « à la fin », l’outil prend la dernière place montrée, pas la queue cachée.
    #expect(folded.placing("quai", in: .tier(.want)).ids(in: .want) == ["quai", "ardoise", "balise", "compas", "phare"])
    #expect(folded.movingZone("quai", by: 1)?.ids(in: .want).first == "quai")
  }

  @Test func anOpenZoneShowsEverythingAndOffersToFold() throws {
    let ranking = CatalogRanking(tiers: [.want: ["ardoise", "balise", "compas", "phare"]])
    let open = CatalogBoardLayout.board(ids: ids, ranking: ranking, width: 300, expanded: .tier(.want))
    #expect(open.ids(in: .tier(.want)) == ["ardoise", "balise", "compas", "phare"])
    #expect(open.hidden(in: .tier(.want)) == 0)
    let layout = CatalogBoardLayout(board: open, width: 300)
    #expect(layout.moreFrames[.tier(.want)] == nil)
    #expect(layout.lessFrame != nil)
    #expect(layout.frames["phare"]!.minY > layout.frames["ardoise"]!.minY)
    // Ouverte, on y range à loisir : la queue est une vraie queue.
    #expect(open.placing("quai", in: .tier(.want)).ids(in: .want).last == "quai")
    #expect(try #require(open.movingRank("phare", by: -1)).ids(in: .want) == ["ardoise", "balise", "phare", "compas"])
  }

  // MARK: Le rangement

  @Test func tilesWrapAndZonesStack() {
    let layout = CatalogBoardLayout(board: board([.want: ["ardoise", "balise"]]), width: 300)
    // 300 de large : deux tuiles par rangée dans une bande (après son nom), trois dans « à classer ».
    let tray = layout.zones[0], want = layout.zones[1]
    #expect(tray.columns == 3)
    #expect(want.columns == 2)
    #expect(layout.frames["compas"]!.minY == layout.frames["phare"]!.minY)
    #expect(layout.frames["quai"]!.minY > layout.frames["compas"]!.minY)
    #expect(abs(want.frame.minY - tray.frame.maxY - CatalogBoardLayout.Metrics.zoneGap) < 0.001)
    #expect(layout.frames["balise"]!.minX > layout.frames["ardoise"]!.minX)
    #expect(abs(layout.height - layout.zones.last!.frame.maxY) < 0.001)
    for frame in layout.frames.values { #expect(frame.maxX <= 300) }
  }

  @Test func aPointSaysWhereTheTileWouldLand() throws {
    let start = board([.want: ["ardoise", "balise"]])
    let layout = CatalogBoardLayout(board: start, width: 600)
    let first = try #require(layout.frames["ardoise"]), second = try #require(layout.frames["balise"])
    #expect(try #require(layout.target(at: CGPoint(x: first.minX + 5, y: first.midY))) == (.tier(.want), 0))
    #expect(try #require(layout.target(at: CGPoint(x: first.maxX - 5, y: first.midY))) == (.tier(.want), 1))
    #expect(try #require(layout.target(at: CGPoint(x: second.maxX + 200, y: second.midY))) == (.tier(.want), 2))
    // Une bande vide accueille à la première place ; au-dessus du mur, c’est « à classer ».
    #expect(try #require(layout.target(at: CGPoint(x: 300, y: layout.zones[4].frame.midY))) == (.tier(.meh), 0))
    #expect(try #require(layout.target(at: CGPoint(x: 300, y: -40))).zone == .tray)
  }

  @Test func upAndDownPickTheNearestTileInTheNextRow() {
    let layout = CatalogBoardLayout(board: board([.want: ["ardoise", "balise"], .maybe: ["quai"]]), width: 600)
    #expect(layout.neighbor(of: "compas", vertical: 1) == "ardoise")
    #expect(layout.neighbor(of: "balise", vertical: 1) == "quai")
    #expect(layout.neighbor(of: "quai", vertical: -1) == "ardoise")
    #expect(layout.neighbor(of: "quai", vertical: 1) == nil)
  }
}
