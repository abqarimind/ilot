import IlotCore
import SwiftUI

/// La fenêtre de l’Atelier, à la manière d’une app Apple : barre latérale du système (en verre sous macOS 26) avec les
/// pages puis les clients, la page à droite, titre et actions dans la barre d’outils. Changer de page reste instantané
/// (geste fréquent, souvent au clavier) ; seule la sélection de la barre latérale suit, comme dans Notes.
struct AtelierRoot: View {
  @Bindable var state: AtelierState
  @State private var columns: NavigationSplitViewVisibility = .all

  var body: some View {
    NavigationSplitView(columnVisibility: $columns) {
      AtelierSidebar(state: state)
        // Avec la visibilité des colonnes tenue par l’état, la largeur de colonne seule est ignorée (fenêtre créée
        // vide) : le contenu impose la sienne, comme dans les Réglages.
        .frame(minWidth: 220)
        .navigationSplitViewColumnWidth(min: 220, ideal: 220, max: 300)
        // Le bouton de la barre latérale au bord droit de la colonne, au-dessus de ce qu’il replie.
        .toolbar(removing: .sidebarToggle)
        .toolbar {
          if #available(macOS 26, *) { ToolbarSpacer(.flexible) }
          ToolbarItem { SidebarToggle(columns: $columns) }
        }
    } detail: {
      detail
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
    .toolbar {
      // Barre latérale repliée : le bouton revient en tête de la barre d’outils pour la rouvrir.
      if columns == .detailOnly {
        ToolbarItem(placement: .navigation) { SidebarToggle(columns: $columns) }
      }
      ToolbarItem(placement: .navigation) { ScopePicker(state: state) }
      SeanceToolbar(state: state)
    }
    // Changer de client ou de page referme la fiche ouverte.
    .onChange(of: state.place) { state.projectPath = [] }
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
    .safeAreaInset(edge: .bottom, spacing: 0) {
      status
        .padding(.horizontal, Space.l)
        .padding(.vertical, Space.m)
    }
  }

  @ViewBuilder
  private func row(_ place: AtelierPlace) -> some View {
    // Ce qui t’attend se voit depuis n’importe quelle page : un compte sur « Aujourd’hui », comme dans Mail.
    if place == .today, !state.waiting.isEmpty {
      Label(place.title, systemImage: place.symbol).badge(state.waiting.count).tag(place)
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

/// Agence ou Clients, en haut à gauche comme dans Claude : ce qu’on fait pour faire grandir sa propre activité, ou pour
/// d’autres. Change les projets et la barre latérale ; la journée et la semaine restent entières.
struct ScopePicker: View {
  @Bindable var state: AtelierState

  var body: some View {
    Picker("Pour qui", selection: Binding(get: { state.scope }, set: { scope in
      state.scope = scope
      // Un client de l’autre côté n’a plus sa place : retour à la liste des projets.
      if case .client = state.place { state.go(to: .projects) }
    })) {
      // Des mots, pas des icônes : un immeuble et deux silhouettes ne disaient pas « pour qui » (`segmented-controls.md`).
      Text("Agence").tag(ProjectAudience.agency)
      Text("Clients").tag(ProjectAudience.client)
    }
    .pickerStyle(.segmented)
    .fixedSize()
    .help(state.scope == .agency ? "Agence : ce que tu fais pour faire grandir ta propre activité" : "Clients : ce que tu fais pour d’autres")
  }
}

/// La séance, toujours à portée dans la barre d’outils : « Démarrer » (menu pour la durée), ou l’heure de fin
/// (menu pour terminer). ⌘↩ fait le geste principal.
struct SeanceToolbar: ToolbarContent {
  @Bindable var state: AtelierState

  var body: some ToolbarContent {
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
          Label("Jusqu’à " + IslandText.clock(seance.plannedEnd, calendar: state.calendar), systemImage: "record.circle")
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
