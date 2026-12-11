import IlotCore
import SwiftUI

/// « Projets » (ou les projets d’un client) : une liste du système, groupée par client, du plus récent au plus ancien.
/// Un clic ouvre la fiche ; flèches et ↩ au clavier ; clic droit pour reprendre, afficher dans le Finder ou archiver.
/// La recherche, la présentation et le menu des archives sont dans la barre d’outils.
struct ProjectsPage: View {
  @Bindable var state: AtelierState
  /// Clé du client choisi dans la barre latérale ; `nil` : tous les projets.
  let client: String?
  @FocusState private var searchFocused: Bool

  var body: some View {
    let visible = visibleProjects
    let groups = client == nil ? Self.groups(visible) : [(client: title, items: Self.sorted(visible))]
    Group {
      if visible.isEmpty {
        empty
      } else if state.projectsLayout == .cycles {
        CyclesGrid(state: state, groups: groups, showsHeaders: client == nil)
      } else {
        List {
          ForEach(groups, id: \.client) { group in
            Section {
              ForEach(group.items) { item in
                NavigationLink(value: item.card.root) {
                  ProjectRow(item: item, now: state.now, calendar: state.calendar, step: state.stepLabel(item.card),
                             showsClient: Self.mixedGroups.contains(group.client), health: state.loopHealth(item))
                }
                .contextMenu { ProjectMenu(state: state, item: item) }
              }
            } header: {
              if client == nil {
                Text(group.client)
              }
            }
          }
        }
        .listStyle(.inset)
        .motion(AtelierMotion.spring, value: visible.map(\.id))
      }
    }
    .navigationTitle(title)
    .navigationSubtitle(subtitle(visible: visible))
    .searchable(text: $state.projectQuery, placement: .toolbar, prompt: "Rechercher un projet")
    .searchFocused($searchFocused)
    .onChange(of: state.searchRequests) { searchFocused = true }
    .toolbar {
      // La présentation, les archives, la séance, puis la recherche au bord.
      ToolbarItem(placement: .primaryAction) {
        Picker("Présentation", selection: $state.projectsLayout) {
          Label("Liste", systemImage: "list.bullet").tag(ProjectsLayout.list)
          Label("Cycles", systemImage: "circle.circle").tag(ProjectsLayout.cycles)
        }
        .pickerStyle(.segmented)
        .labelStyle(.iconOnly)
        .help("Liste, ou les cycles de chaque projet en anneaux")
      }
      // Un espace : sans lui, le menu se lisait comme un troisième segment de « Liste / Cycles ».
      if #available(macOS 26, *) { ToolbarSpacer(.fixed, placement: .primaryAction) }
      ToolbarItem(placement: .primaryAction) {
        // Un menu plutôt que « En cours / Archivés » en segments : les archives sont l’exception. La coche dit ce qui
        // est affiché, le symbole plein et le sous-titre le redisent quand on regarde les archives.
        Menu {
          Picker("Afficher", selection: $state.showArchived) {
            Text("Projets en cours").tag(false)
            Text("Projets archivés").tag(true)
          }
          .pickerStyle(.inline)
          .labelsHidden()
        } label: {
          Label("Archives", systemImage: state.showArchived ? "archivebox.fill" : "archivebox")
        }
        .menuIndicator(.hidden)
        .help(state.showArchived ? "Projets archivés affichés" : "Afficher les projets en cours ou archivés")
      }
      SeanceToolbar(state: state)
      // La recherche vient après, toujours au bord : un espace pour ne pas la coller à la séance.
      if #available(macOS 26, *) { ToolbarSpacer(.fixed, placement: .primaryAction) }
    }
  }

  private var visibleProjects: [ProjectItem] {
    let query = state.projectQuery.trimmingCharacters(in: .whitespaces)
    return state.projects.filter { item in
      guard item.card.archived == state.showArchived, state.inScope(item) else { return false }
      if let client, item.card.client.map(ProjectPaths.clientKey) != client { return false }
      guard !query.isEmpty else { return true }
      return [item.card.name, item.card.client ?? "", item.card.intent ?? ""]
        .contains { $0.localizedStandardContains(query) }
    }
  }

  private var title: String {
    guard let client else { return state.scope == .agency ? "Projets de l’agence" : "Projets clients" }
    return Self.clients(state.projects, includeArchived: true).first { $0.key == client }?.name ?? "Client"
  }

  @ViewBuilder
  private var empty: some View {
    if !state.projectQuery.trimmingCharacters(in: .whitespaces).isEmpty {
      ContentUnavailableView("Aucun projet ne correspond à «\u{202F}\(state.projectQuery)\u{202F}»", systemImage: "magnifyingglass",
                             description: Text("Vérifie l’orthographe ou essaie un autre mot."))
    } else if state.showArchived {
      ContentUnavailableView("Aucun projet archivé", systemImage: "archivebox")
    } else if state.discovering {
      ContentUnavailableView("Recherche des projets…", systemImage: "magnifyingglass")
    } else {
      ContentUnavailableView("Aucun projet pour l’instant", systemImage: "folder",
                             description: Text("Un projet apparaît ici dès que tu ouvres une session Claude Code dans son dossier."))
    }
  }

  private func subtitle(visible: [ProjectItem]) -> String {
    var projects = visible.count == 1 ? "1 projet" : "\(visible.count) projets"
    if state.showArchived { projects += visible.count == 1 ? " archivé" : " archivés" }
    let working = visible.filter { $0.live == .working }.count
    let waiting = visible.filter { $0.live == .waiting }.count
    var parts = [projects]
    if working > 0 { parts.append(working == 1 ? "1 agent au travail" : "\(working) agents au travail") }
    if waiting > 0 { parts.append(waiting == 1 ? "1 t’attend" : "\(waiting) t’attendent") }
    return parts.joined(separator: " · ")
  }

  static func sorted(_ items: [ProjectItem]) -> [ProjectItem] {
    items.sorted { ($0.lastActivity ?? .distantPast, $1.card.name) > ($1.lastActivity ?? .distantPast, $0.card.name) }
  }

  /// Clients dans l’ordre de leur projet le plus récent ; « Sans client » en dernier. « Mon Agence » et « mon-agence »
  /// sont le même client, affiché avec l’orthographe de son projet le plus récent.
  static func groups(_ items: [ProjectItem]) -> [(client: String, items: [ProjectItem])] {
    var order: [String] = []
    var names: [String: String] = [:]
    var byClient: [String: [ProjectItem]] = [:]
    for item in sorted(items) {
      let client = item.card.client?.trimmingCharacters(in: .whitespaces).nilIfEmpty
      let key = client.map(ProjectPaths.clientKey) ?? ""
      if byClient[key] == nil {
        order.append(key)
        names[key] = client ?? "Sans client"
      }
      byClient[key, default: []].append(item)
    }
    if let index = order.firstIndex(of: "") { order.append(order.remove(at: index)) }
    // Un client d’un seul projet n’a pas sa propre rangée : ces projets se rejoignent dans « Autres clients »,
    // chaque ligne portant son client.
    let shared = order.filter { byClient[$0, default: []].count > 1 && !$0.isEmpty }
    let alone = order.filter { !shared.contains($0) }.flatMap { byClient[$0, default: []] }
    var result = shared.map { (client: names[$0] ?? "Sans client", items: byClient[$0, default: []]) }
    if !alone.isEmpty { result.append((shared.isEmpty ? "Tous les projets" : "Autres clients", alone)) }
    return result
  }

  static let mixedGroups: Set<String> = ["Autres clients", "Tous les projets"]

  /// Clients de la barre latérale : ceux qui ont un projet en cours, du plus récent au plus ancien.
  static func clients(_ items: [ProjectItem], includeArchived: Bool = false,
                      scope: ProjectAudience? = nil) -> [(key: String, name: String, count: Int)] {
    var order: [String] = []
    var names: [String: String] = [:]
    var counts: [String: Int] = [:]
    for item in sorted(items) where (includeArchived || !item.card.archived)
      && (scope == nil || (item.card.audience ?? .client) == scope) {
      guard let client = item.card.client?.trimmingCharacters(in: .whitespaces).nilIfEmpty else { continue }
      let key = ProjectPaths.clientKey(client)
      if counts[key] == nil {
        order.append(key)
        names[key] = client
      }
      counts[key, default: 0] += 1
    }
    return order.map { (key: $0, name: names[$0] ?? $0, count: counts[$0] ?? 0) }
  }
}

nonisolated extension String {
  var nilIfEmpty: String? { isEmpty ? nil : self }
}

/// Une ligne de projet, sur deux lignes comme dans Mail : nom et état en direct ; intention, phase et jalons.
struct ProjectRow: View {
  let item: ProjectItem
  let now: Date
  let calendar: Calendar
  /// Étape du playbook (« Design »), ou le playbook sans étape.
  var step: String?
  var showsClient = false
  /// La santé de la boucle ; `nil` pour un projet sans rythme.
  var health: LoopHealth?

  var body: some View {
    HStack(alignment: .top, spacing: Space.m) {
      StatusDot(color: liveColor)
        .padding(.top, Space.xs)
      VStack(alignment: .leading, spacing: Space.xs) {
        HStack(alignment: .firstTextBaseline, spacing: Space.s) {
          Text(item.card.name)
            .font(Typo.rowTitle)
            .foregroundStyle(Tone.primary)
            .lineLimit(1)
            .truncationMode(.middle)
          // Le client seulement s’il dit autre chose que le nom : « Phare  Phare » ne disait rien.
          if showsClient, let client = item.card.client?.nilIfEmpty == nil ? "Client à préciser" : item.card.distinctClient {
            Text(client)
              .font(Typo.secondary)
              .foregroundStyle(Tone.secondary)
              .lineLimit(1)
          }
          Spacer(minLength: 8)
          Text(liveText)
            .font(Typo.secondary)
            .monospacedDigit()
            .foregroundStyle(Tone.secondary)
            .lineLimit(1)
            .fixedSize()
        }
        HStack(alignment: .firstTextBaseline, spacing: 8) {
          // Sans intention, rien : la même phrase répétée sur chaque ligne n’apprenait rien.
          if let intent = item.card.intent {
            Text(intent)
              .font(Typo.secondary)
              .foregroundStyle(Tone.secondary)
              .lineLimit(1)
          }
          Spacer(minLength: 8)
          if let health { LoopBadge(health: health) }
          if let step {
            Text(step)
              .font(Typo.legend)
              .foregroundStyle(Tone.secondary)
              .fixedSize()
          }
          if !item.card.milestones.isEmpty {
            HStack(spacing: Space.s) {
              ProgressLine(fraction: item.card.progress ?? 0).frame(width: 36)
              Text("\(item.card.doneCount)/\(item.card.milestones.count)")
                .font(Typo.legend)
                .monospacedDigit()
                .foregroundStyle(Tone.secondary)
            }
            .fixedSize()
          }
        }
      }
    }
    .padding(.vertical, Space.xs)
    .contentShape(Rectangle())
    .accessibilityElement(children: .combine)
  }

  private var liveColor: Color {
    switch item.live {
    case .working: Tone.work
    case .waiting: Signal.waiting
    case .idle: Tone.quaternary
    }
  }

  private var liveText: String {
    switch item.live {
    case .working: return "Un agent travaille"
    case .waiting: return "T’attend"
    case .idle:
      guard let last = item.lastActivity else { return "Au repos" }
      return capitalized(AtelierText.relative(last, now: now, calendar: calendar))
    }
  }
}

/// Menu contextuel d’un projet (clic droit dans la liste, bouton « … » de la fiche).
struct ProjectMenu: View {
  let state: AtelierState
  let item: ProjectItem

  var body: some View {
    Button("Ouvrir la fiche") { state.openProject = item.card.root }
    if let latest = item.sessions.first {
      Button("Reprendre la dernière session") { state.actions?.openDesktopSession(latest) }
    }
    Button("Afficher dans le Finder") { state.actions?.revealFolder(item.card.root) }
    Divider()
    Button(item.card.archived ? "Désarchiver" : "Archiver") {
      state.actions?.edit(item.card.root) { card in
        card.archived.toggle()
        return true
      }
    }
  }
}

/// Barre de jalons faits / total.
struct ProgressLine: View {
  let fraction: Double

  var body: some View {
    MeterBar(fraction: fraction, label: "Jalons faits")
  }
}
