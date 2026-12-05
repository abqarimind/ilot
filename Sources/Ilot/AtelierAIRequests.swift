import Foundation
import IlotCore
import os

nonisolated private let log = Logger(subsystem: "fr.lerouage.ilot", category: "atelier")

/// Ce qu’une demande à l’IA emporte, en valeurs : faits et prompt sont préparés hors de l’acteur principal.
nonisolated struct AIContext: Sendable {
  var now: Date
  var seances: [Seance]
  /// Tableau des sessions en direct : seule source de « ce qui attend maintenant ».
  var live: [Session]
  var resolutions: [String: String?]
  var discovery: ProjectDiscovery
  var journal: ActivityLog
  /// Playbooks : titres du playbook et de l’étape dans les faits d’un projet.
  var playbooks: [Playbook] = Playbook.defaults
  /// Racine → nom choisi sur la fiche.
  var names: [String: String]
}

/// « Faire le point » et « Où on en est » : une seule tentative à la fois, la réponse gardée pour la journée.
final class AtelierAIRequests {
  private let state: AtelierState
  private let cache: AICache
  private var dayTask: Task<Void, Never>?
  private var projectTasks: [String: Task<Void, Never>] = [:]
  /// Jour pour lequel les réponses gardées ont été relues.
  private var reviewsDay: Date?

  init(state: AtelierState, cache: AICache) {
    self.state = state
    self.cache = cache
  }

  func requestDay(_ context: AIContext) {
    guard dayTask == nil else { return }
    guard let executable = ClaudeBridge.locateExecutable() else {
      state.dayReview = .failed(BridgeFailure.missingCLI.message)
      return
    }
    let cache = self.cache
    state.dayReview = .loading
    dayTask = Task { [weak self] in
      let result = await Self.day(executable: executable, context: context, cache: cache)
      guard let self else { return }
      self.dayTask = nil
      self.state.dayReview = Self.state(of: result)
    }
  }

  func requestProject(_ item: ProjectItem, context: AIContext) {
    let root = item.card.root
    guard projectTasks[root] == nil else { return }
    guard let executable = ClaudeBridge.locateExecutable() else {
      state.projectReviews[root] = .failed(BridgeFailure.missingCLI.message)
      return
    }
    let cache = self.cache
    state.projectReviews[root] = .loading
    projectTasks[root] = Task { [weak self] in
      let result = await Self.project(executable: executable, card: item.card, sessions: item.sessions,
                                      context: context, cache: cache)
      guard let self else { return }
      self.projectTasks[root] = nil
      self.state.projectReviews[root] = Self.state(of: result)
    }
  }

  // MARK: Réponses gardées

  /// Premier passage du jour : les réponses déjà obtenues aujourd’hui sont à relire (hors de l’acteur principal).
  func reviewsToLoad(now: Date, calendar: Calendar, roots: [String]) -> ReviewLoad? {
    reviewsDay == calendar.startOfDay(for: now) ? nil : ReviewLoad(cache: cache, roots: roots)
  }

  /// Les réponses relues reviennent sans rien redemander. Une demande en cours, ou une réponse déjà obtenue
  /// aujourd’hui, reste telle quelle.
  func apply(_ reviews: CachedReviews, roots: [String]) {
    guard reviewsDay != reviews.day else { return }
    reviewsDay = reviews.day
    func keeps<Value>(_ current: AIState<Value>?) -> Bool {
      switch current {
      case .loading: true
      case .ready(_, let at): at >= reviews.day
      default: false
      }
    }
    if dayTask == nil, !keeps(state.dayReview) {
      state.dayReview = reviews.dayReview.map { .ready($0.value, at: $0.createdAt) } ?? .idle
    }
    for root in roots where projectTasks[root] == nil && !keeps(state.projectReviews[root]) {
      state.projectReviews[root] = reviews.projects[root].map { .ready($0.value, at: $0.createdAt) }
    }
  }

  // MARK: Hors de l’acteur principal

  @concurrent
  private static func day(executable: URL, context: AIContext, cache: AICache) async
    -> Result<CachedAnswer<DayReview>, BridgeFailure> {
    let now = context.now
    let calendar = Calendar.autoupdatingCurrent
    let dayStart = calendar.startOfDay(for: now)
    let day = DateInterval(start: dayStart, end: calendar.date(byAdding: .day, value: 1, to: dayStart) ?? now)
    let records = context.journal.records(in: DateInterval(start: dayStart.addingTimeInterval(-ActivityStats.staleAfter),
                                                           end: now))
    let keys = KeyResolver(discovery: context.discovery, resolutions: context.resolutions)
    let facts = AtelierAI.dayFacts(
      records: records, period: day, now: now,
      seances: context.seances.filter { $0.interval(now: now).intersects(day) }, live: context.live,
      projectKey: keys.key, projectName: { context.names[$0] ?? ProjectPaths.name(ofRoot: $0) }, calendar: calendar)
    let prompt = AtelierAI.dayPrompt(facts, calendar: calendar)
    return await answer(executable: executable, prompt: prompt, parse: AtelierAI.parseDay, cache: cache,
                        url: cache.dayURL(for: now))
  }

  @concurrent
  private static func project(executable: URL, card: ProjectCard, sessions: [DesktopSession], context: AIContext,
                              cache: AICache) async -> Result<CachedAnswer<ProjectReview>, BridgeFailure> {
    let now = context.now
    let records = context.journal.records(in: DateInterval(start: now.addingTimeInterval(-AtelierAI.projectWindow),
                                                           end: now))
    let keys = KeyResolver(discovery: context.discovery, resolutions: context.resolutions)
    let prompt = AtelierAI.projectPrompt(card: card, sessions: sessions, records: records, now: now,
                                         projectKey: keys.key, playbooks: context.playbooks)
    return await answer(executable: executable, prompt: prompt, parse: AtelierAI.parseProject, cache: cache,
                        url: cache.projectURL(root: card.root, day: now))
  }

  /// Une seule tentative : la réponse lue et gardée pour la journée, ou la cause de l’échec.
  private nonisolated static func answer<Value: Codable & Sendable & Equatable>(
    executable: URL, prompt: String, parse: (String) -> Value?, cache: AICache, url: URL
  ) async -> Result<CachedAnswer<Value>, BridgeFailure> {
    switch await ClaudeBridge.runText(executable: executable, prompt: prompt) {
    case .failure(let failure):
      return .failure(failure)
    case .success(let text):
      guard let value = parse(text) else { return .failure(.unusable) }
      let now = Date()
      do {
        try cache.save(value, at: now, to: url)
      } catch {
        log.error("Réponse de l’IA non gardée : \(error.localizedDescription, privacy: .public)")
      }
      return .success(CachedAnswer(createdAt: now, value: value))
    }
  }

  private static func state<Value>(of result: Result<CachedAnswer<Value>, BridgeFailure>) -> AIState<Value> {
    switch result {
    case .success(let answer): .ready(answer.value, at: answer.createdAt)
    case .failure(let failure): .failed(failure.message)
    }
  }
}
