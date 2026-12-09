import IlotCore
import SwiftUI

/// La fenêtre de l’Atelier, à la manière d’une app Apple : barre latérale du système (en verre sous macOS 26) avec les
/// pages puis les clients, la page à droite, titre et actions dans la barre d’outils. Changer de page reste instantané
/// (geste fréquent, souvent au clavier) ; seule la sélection de la barre latérale suit, comme dans Notes.
struct AtelierRoot: View {
  @Bindable var state: AtelierState
  /// La page quittée pour un détour (catalogue, guides) : y revenir retrouve la fiche qu’on lisait.
  @State private var beforeDetour: AtelierPlace?
  var body: some View {
    let columns = Binding<NavigationSplitViewVisibility>(
      get: { state.sidebarCollapsed ? .detailOnly : .all },
      set: { visibility in state.sidebarCollapsed = visibility == .detailOnly })
    NavigationSplitView(columnVisibility: columns) {
      AtelierSidebar(state: state)
        // Avec la visibilité des colonnes tenue par l’état, la largeur de colonne seule est ignorée (fenêtre créée
        // vide) : le contenu impose la sienne, comme dans les Réglages.
        .frame(minWidth: 220)
        .navigationSplitViewColumnWidth(min: 220, ideal: 220, max: 300)
        // Le bouton de la barre latérale au bord droit de la colonne, au-dessus de ce qu’il replie.
        .toolbar(removing: .sidebarToggle)
        .toolbar {
          if #available(macOS 26, *) { ToolbarSpacer(.flexible) }
          ToolbarItem { SidebarToggle(columns: columns) }
        }
    } detail: {
      detail
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .safeAreaInset(edge: .bottom, spacing: 0) {
          if let notice = state.packageNotice {
            PackageNotice(text: notice) { state.packageNotice = nil }
          }
        }
    }
    // L’écran d’installation d’un paquet (double-clic sur une archive, ou Réglages) : le fermer jette ce qui a été ouvert.
    .sheet(item: Binding(get: { state.packageInstall }, set: { request in
      guard request == nil else { return }
      if let actions = state.actions { actions.cancelPackage() } else { state.packageInstall = nil }
    })) { request in
      PackageInstallSheet(state: state, request: request)
    }
    // L’affiche d’un playbook : Réglages › Playbooks, ou le bouton « Playbook » de la carte d’un projet.
    .sheet(item: Binding(get: { state.poster }, set: { state.poster = $0 })) { request in
      PlaybookPosterSheet(state: state, request: request)
    }
    // Changer de client ou de page referme la fiche ouverte. Un détour par les guides (lien « Qu’est-ce qu’un
    // playbook ? » d’une fiche) ou par le catalogue la garde, si l’on revient là d’où l’on venait ; chaque détour
    // garde aussi sa propre pile.
    .onChange(of: state.place) { old, new in
      if new?.isDetour == true {
        if old?.isDetour != true { beforeDetour = old }
        return
      }
      if old?.isDetour == true, new == beforeDetour { return }
      // Une fiche ouverte depuis « Ce qui t’attend » : la pile repart d’elle.
      state.projectPath = state.pendingProject.map { [$0] } ?? []
      state.pendingProject = nil
    }
  }

  @ViewBuilder
  private var detail: some View {
    switch state.place ?? .today {
    // Chaque page dans sa pile, comme Projets : hors pile, la fenêtre garde son titre « Atelier » à l’ouverture au lieu
    // du titre de la page (`toolbars.md` › « Don’t title windows with your app name »).
    case .today: NavigationStack { TodayPage(state: state) }
    case .projects: ProjectsStack(state: state, client: nil)
    case .client(let key): ProjectsStack(state: state, client: key)
    case .week: NavigationStack { WeekPage(state: state) }
    case .catalogue: CatalogueStack(state: state)
    case .guides: GuidesStack(state: state)
    }
  }
}

/// Liste des projets et fiches ouvertes : la pile donne le ‹ de la barre d’outils et ⌘[.
struct ProjectsStack: View {
  @Bindable var state: AtelierState
  let client: String?

  var body: some View {
    NavigationStack(path: $state.projectPath) {
      ProjectsPage(state: state, client: client)
        .navigationDestination(for: String.self) { root in
          if let item = state.project(root) {
            ProjectDetailPage(state: state, item: item)
          } else {
            EmptyNote(symbol: "questionmark.folder", title: "Ce projet n’est plus dans la liste.")
              .padding(Space.xxl)
              .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
          }
        }
    }
  }
}

struct AtelierSidebar: View {
  @Bindable var state: AtelierState

  var body: some View {
    List(selection: $state.place) {
      Section {
        ForEach(AtelierPlace.pages, id: \.self) { place in
          row(place)
        }
      }
      // Le catalogue et les guides à part des pages du jour : on y vient pour chercher ou apprendre, pas dix fois par
      // jour (pas de ⌘4).
      Section {
        ForEach([AtelierPlace.catalogue, .guides], id: \.self) { place in
          Label(place.title, systemImage: place.symbol).tag(place)
        }
      }
      let clients = ProjectsPage.clients(state.projects, scope: state.scope)
      if !clients.isEmpty {
        // Dépliage tenu par l’état : la section implicite se repliait mais ne se rouvrait plus.
        Section(state.scope == .agency ? "Marques" : "Clients", isExpanded: $state.clientsExpanded) {
          ForEach(clients, id: \.key) { client in
            Label(client.name, systemImage: "folder")
              .badge(client.count)
              .tag(AtelierPlace.client(client.key))
              .contextMenu {
                Button("Afficher les projets") { state.go(to: .client(client.key)) }
              }
          }
        }
      }
    }
    .listStyle(.sidebar)
    // « Pour qui » en tête de la barre latérale : il change ce qu’elle liste (Marques ou Clients) et les projets. Hors de
    // la barre d’outils, il ne se colle plus au titre ni au ‹ de la fiche ; barre masquée, le menu Présentation le garde.
    .safeAreaInset(edge: .top, spacing: 0) {
      ScopePicker(state: state)
        // Aligné sur la sélection des lignes, pas sur leur texte.
        .padding(.horizontal, Space.s)
        .padding(.bottom, Space.s)
    }
    .safeAreaInset(edge: .bottom, spacing: 0) {
      status
        .padding(.horizontal, Space.l)
        .padding(.vertical, Space.m)
    }
  }

  @ViewBuilder
  private func row(_ place: AtelierPlace) -> some View {
    // Ce qui t’attend se voit depuis n’importe quelle page : un compte sur « Aujourd’hui », comme dans Mail.
    if place == .today, case let count = state.attention.entries.count, count > 0 {
      Label(place.title, systemImage: place.symbol).badge(count).tag(place)
    } else {
      Label(place.title, systemImage: place.symbol).tag(place)
    }
  }

  /// En bas : ce que font les agents et la séance, d’un coup d’œil.
  private var status: some View {
    VStack(alignment: .leading, spacing: 8) {
      statusLine(color: state.workingCount > 0 ? Tone.work : Tone.quaternary,
                 text: state.workingCount == 0 ? "Aucun agent au travail"
                   : IslandText.agents(state.workingCount) + " au travail")
      if !state.waiting.isEmpty {
        statusLine(color: Signal.waiting,
                   text: state.waiting.count == 1 ? "1 session t’attend" : "\(state.waiting.count) sessions t’attendent")
      }
      if let seance = state.seance {
        statusLine(color: Tone.secondary,
                   text: "Séance jusqu’à " + IslandText.clock(seance.plannedEnd, calendar: state.calendar))
      } else {
        statusLine(color: Tone.quaternary, text: "Hors séance")
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .motion(AtelierMotion.spring, value: state.waiting.count)
    .motion(AtelierMotion.spring, value: state.seance != nil)
  }

  private func statusLine(color: Color, text: String) -> some View {
    HStack(spacing: 8) {
      StatusDot(color: color)
      Text(text)
        .font(Typo.legend)
        .monospacedDigit()
        .foregroundStyle(Tone.secondary)
        .lineLimit(1)
        .contentTransition(.numericText())
    }
    .transition(.opacity)
  }
}

/// Afficher ou masquer la barre latérale, comme le bouton du système (même symbole, même raccourci ⌃⌘S).
struct SidebarToggle: View {
  @Binding var columns: NavigationSplitViewVisibility
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    Button {
      withAnimation(reduceMotion ? nil : .default) { columns = columns == .detailOnly ? .all : .detailOnly }
    } label: {
      Label(columns == .detailOnly ? "Afficher la barre latérale" : "Masquer la barre latérale",
            systemImage: "sidebar.left")
    }
    .help(columns == .detailOnly ? "Afficher la barre latérale (⌃⌘S)" : "Masquer la barre latérale (⌃⌘S)")
  }
}

/// Agence ou Clients, en tête de la barre latérale : ce qu’on fait pour faire grandir sa propre activité, ou pour
/// d’autres. Change les projets et la barre latérale ; la journée et la semaine restent entières.
struct ScopePicker: View {
  @Bindable var state: AtelierState

  var body: some View {
    Picker("Pour qui", selection: Binding(get: { state.scope }, set: { scope in state.choose(scope: scope) })) {
      // Des mots, pas des icônes : un immeuble et deux silhouettes ne disaient pas « pour qui » (`segmented-controls.md`).
      Text("Agence").tag(ProjectAudience.agency)
      Text("Clients").tag(ProjectAudience.client)
    }
    .pickerStyle(.segmented)
    .labelsHidden()
    // Deux moitiés égales sur toute la largeur de la colonne, comme un sélecteur de navigateur.
    .frame(maxWidth: .infinity)
    .help(state.scope == .agency ? "Agence : ce que tu fais pour faire grandir ta propre activité" : "Clients : ce que tu fais pour d’autres")
  }
}

/// La séance, toujours à portée dans la barre d’outils : « Démarrer » (menu pour la durée), ou l’heure de fin
/// (menu pour terminer). ⌘↩ fait le geste principal. Chaque page la pose en dernier, après ses propres gestes : elle
/// garde la même place d’une page à l’autre, séparée d’eux par un espace fixe (`toolbars.md` › « Keep actions with
/// text labels separate »).
struct SeanceToolbar: ToolbarContent {
  @Bindable var state: AtelierState

  var body: some ToolbarContent {
    if #available(macOS 26, *) { ToolbarSpacer(.fixed, placement: .primaryAction) }
    ToolbarItem(placement: .primaryAction) {
      if let seance = state.seance {
        Menu {
          Button("Prolonger…") {
            state.extendMinutes = 30
            state.extendingSeance = true
            state.go(to: .today)
          }
          Button("Terminer la séance") { state.actions?.endSeance() }
        } label: {
          Label("Jusqu’à " + IslandText.clock(seance.plannedEnd, calendar: state.calendar), systemImage: "timer")
            .labelStyle(.titleAndIcon)
        }
        .help("Séance en cours : l’îlot veille jusqu’à " + IslandText.clock(seance.plannedEnd, calendar: state.calendar))
      } else {
        Menu {
          ForEach(endChoices, id: \.label) { choice in
            Button(choice.label) { state.actions?.startSeance(until: choice.end) }
          }
        } label: {
          Label("Démarrer la séance", systemImage: "play.fill")
            .labelStyle(.titleAndIcon)
        } primaryAction: {
          state.actions?.startSeance(until: Date().addingTimeInterval(TimeInterval(state.seanceMinutes * 60)))
        }
        .help("Démarrer une séance de " + IslandText.duration(seconds: TimeInterval(state.seanceMinutes * 60)) + " (⌘↩)")
      }
    }
  }

  private var endChoices: [(label: String, end: Date)] {
    var choices: [(String, Date)] = [
      ("Pendant 1\u{202F}h", state.now.addingTimeInterval(3600)),
      ("Pendant 2\u{202F}h", state.now.addingTimeInterval(7200)),
      ("Pendant 3\u{202F}h", state.now.addingTimeInterval(3 * 3600)),
    ]
    if let end = state.workdayEnd { choices.append(("Jusqu’à " + IslandText.clock(end, calendar: state.calendar), end)) }
    return choices
  }
}
