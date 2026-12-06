import Foundation

/// Les textes du fil d’« Aujourd’hui » : la phrase de tête, la bulle du survol et les séquences de la liste.
extension AtelierText {
  /// Longueur d’une demande dans la liste ; au-delà, coupée sur un mot.
  public static let requestLimit = 80

  /// Ce que la bande de chiffres ne dit pas : où est allé le temps d’agents. Rien sous une minute.
  /// - Parameter lanes: nom et temps d’agents de chaque projet, dans n’importe quel ordre.
  public static func threadSummary(_ lanes: [(name: String, worked: TimeInterval)]) -> String? {
    let busy = lanes.filter { $0.worked >= 60 }.sorted { $0.worked > $1.worked }
    guard let first = busy.first else { return nil }
    let lead = first.name + " (" + IslandText.duration(seconds: first.worked) + ")"
    guard busy.count > 1 else {
      return (lanes.count > 1 ? "Un seul projet au travail aujourd’hui : " : "Un seul projet aujourd’hui : ") + lead + "."
    }
    let second = busy[1]
    // « Aujourd’hui » : la bande de chiffres, au-dessus, compte la séance en cours quand il y en a une.
    return "Aujourd’hui, surtout " + lead + ", puis " + second.name + " (" + IslandText.duration(seconds: second.worked) + ")."
  }

  /// Le temps d’agents d’un couloir, à droite de la frise.
  public static func laneWorked(_ seconds: TimeInterval) -> String {
    seconds < 60 ? "<\u{202F}1\u{202F}min" : IslandText.duration(seconds: seconds)
  }

  /// Une demande telle que le fil la cite ; rien si elle n’a pas de texte.
  public static func prompt(_ prompt: FeedPrompt) -> String? {
    switch prompt {
    case .request(let text): clip(text, requestLimit)
    case .command(let name): name
    case .taskNotification: "tâche de fond terminée"
    case .automatic: "message de Claude Code"
    case .none: nil
    }
  }

  /// « au travail depuis 9 h 20 », « t’attend depuis 9 h 30 ».
  public static func momentState(_ state: ThreadMoment.State, calendar: Calendar = .autoupdatingCurrent) -> String {
    switch state {
    case .working(let since): "au travail depuis " + IslandText.clock(since, calendar: calendar)
    case .waiting(let since): "t’attend depuis " + IslandText.clock(since, calendar: calendar)
    }
  }

  /// La seconde ligne d’un projet dans la bulle : sa demande s’il travaille, la réponse de l’agent s’il attend.
  public static func momentDetail(_ lane: ThreadMoment.Lane) -> String? {
    switch lane.state {
    case .working: prompt(lane.request)
    case .waiting: FeedOutcome.sentence(lane.outcome) ?? prompt(lane.request)
    }
  }

  /// La coupure de la frise, au survol.
  public static func fold(_ fold: ThreadScale.Fold, calendar: Calendar = .autoupdatingCurrent) -> String {
    "Aucun agent au travail de " + IslandText.clock(fold.quiet.start, calendar: calendar) + " à "
      + IslandText.clock(fold.quiet.end, calendar: calendar)
  }

  /// « 9 h – 10 h 47 », ou une seule heure quand les deux tombent dans la même minute.
  public static func span(from start: Date, to end: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
    let from = IslandText.clock(start, calendar: calendar)
    let to = IslandText.clock(end, calendar: calendar)
    return from == to ? from : from + " – " + to
  }

  /// « 4 échanges · 1 question · 2 autorisations » ; rien pour un seul échange sans attente.
  public static func episodeCounts(_ episode: DayEpisode) -> String? {
    var parts: [String] = []
    let exchanges = episode.exchanges.count
    if exchanges > 1 { parts.append("\(exchanges) échanges") }
    if episode.questions > 0 { parts.append(count(episode.questions, "question", "questions")) }
    if episode.permissions > 0 { parts.append(count(episode.permissions, "autorisation", "autorisations")) }
    return parts.isEmpty ? nil : parts.joined(separator: " · ")
  }

  /// Ce que dit une séquence : sa première vraie demande ; sans demande du jour, l’attente qu’elle contient.
  public static func episodeTitle(_ episode: DayEpisode) -> String {
    switch episode.kind {
    case .gate(let verdict, _): return PlaybookText.feed(verdict: verdict)
    case .limit: return "limite d’usage atteinte"
    case .exchanges: break
    }
    if let text = prompt(episode.lead) { return text }
    guard episode.exchanges.isEmpty else { return "une demande" }
    return episode.questions > 0 ? "l’agent te pose une question" : "l’agent demande une autorisation"
  }

  /// Un échange d’une séquence dépliée : ce qui s’est passé, et à droite le travail de l’agent.
  public static func exchangeLine(_ event: FeedEvent) -> (text: String, detail: String?) {
    switch event.kind {
    case .prompt(let text, _, let worked, let ongoing):
      return (prompt(FeedPrompt.read(text)) ?? "une demande", ongoing ? "en cours" : laneWorked(worked))
    case .question:
      return ("l’agent te pose une question", nil)
    case .permission(let tool) where tool == DayEpisode.questionTool:
      return ("l’agent te pose une question", nil)
    case .permission(let tool):
      return ("l’agent demande une autorisation" + (tool.map { " · " + $0 } ?? ""), nil)
    case .limit:
      return ("limite d’usage atteinte", nil)
    case .gate(let verdict, _):
      return (PlaybookText.feed(verdict: verdict), nil)
    case .seanceStart, .seanceEnd:
      return (feedLine(event).text, nil)
    }
  }

  /// Le bouton sous la liste, qui montre ou cache les séquences les plus anciennes.
  public static func olderEpisodes(_ hidden: Int, expanded: Bool) -> String {
    if expanded { return "Masquer les plus anciennes" }
    return hidden == 1 ? "Voir la plus ancienne" : "Voir les \(hidden) plus anciennes"
  }

  private static func count(_ value: Int, _ one: String, _ many: String) -> String {
    "\(value) " + (value == 1 ? one : many)
  }
}
