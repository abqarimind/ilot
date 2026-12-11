import IlotCore
import SwiftUI

/// Fiche d’un projet : la fiche modifiable, l’intention, les jalons ; dans le panneau de droite (⌥⌘I), « Où on en
/// est », l’activité et les sessions. Les gestes sont dans la barre d’outils ; ‹ et ⌘[ reviennent à la liste.
struct ProjectDetailPage: View {
  @Bindable var state: AtelierState
  let item: ProjectItem
  /// La hauteur de la barre d’outils au-dessus de la fiche : le panneau de droite commence à la même hauteur.
  @State private var toolbarInset: CGFloat = 52

  var body: some View {
    PageScaffold {
      NextGateCard(state: state, item: item)
      CardSheet(state: state, card: item.card)
      IntentCard(state: state, card: item.card)
      MilestonesCard(state: state, card: item.card)
    }
    .frame(maxWidth: 820, alignment: .topLeading)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { toolbarInset = $0 }
    // « Nouveau cycle » : la leçon d’abord. Fermer la feuille sans répondre ne décide rien.
    .sheet(item: Binding(get: { state.lessonRequest.flatMap { $0.root == item.card.root ? $0 : nil } },
                         set: { if $0 == nil { state.lessonRequest = nil } })) { request in
      LessonSheet(state: state, request: request)
    }
    // Une fiche par projet : changer de projet repart de la fiche enregistrée.
    .id(item.card.root)
    .navigationTitle(item.card.name)
    .navigationSubtitle(subtitle)
    .inspector(isPresented: $state.showsInspector) {
      ScrollView(.vertical) {
        VStack(alignment: .leading, spacing: Space.l) {
          ProjectReviewCard(state: state, item: item)
          Divider()
          ProjectActivityCard(state: state, item: item)
          Divider()
          DesktopSessionsCard(state: state, item: item)
        }
        .padding(Space.l)
        // Le panneau recevait la marge de la barre d’outils deux fois : un vide sous la barre, puis « Où on en
        // est ». Sans marge système, la même hauteur que la fiche.
        .padding(.top, toolbarInset)
      }
      .ignoresSafeArea(.container, edges: .top)
      .inspectorColumnWidth(min: 280, ideal: 310, max: 380)
    }
    .toolbar {
      if let latest = item.sessions.first {
        ToolbarItem(placement: .primaryAction) {
          // En mots : le geste principal de la fiche, qu’aucun symbole ne dit.
          Button("Reprendre") {
            state.actions?.openDesktopSession(latest)
          }
          .help("Reprendre la dernière session dans Claude")
        }
        // Un mot contre un symbole se lirait comme un seul bouton (`toolbars.md` › « Keep actions with text labels
        // separate »).
        if #available(macOS 26, *) { ToolbarSpacer(.fixed, placement: .primaryAction) }
      }
      ToolbarItem(placement: .primaryAction) {
        Menu {
          // « Faire le point » ouvre le panneau, où sa carte a aussi son bouton : ici, il rejoint les autres gestes.
          Button("Faire le point", systemImage: "checklist") {
            state.showsInspector = true
            state.actions?.requestProjectReview(root: item.card.root)
          }
          Divider()
          ProjectMenu(state: state, item: item)
        } label: {
          Label("Plus", systemImage: "ellipsis")
        }
        // Les points de suspension disent déjà « menu » : sans flèche, le bouton prend moins de place.
        .menuIndicator(.hidden)
        .help("Faire le point, afficher dans le Finder, archiver…")
      }
      SeanceToolbar(state: state)
      // Le bouton du panneau au bord droit, séparé de la séance : un mot ne se colle pas à un symbole.
      if #available(macOS 26, *) { ToolbarSpacer(.fixed, placement: .primaryAction) }
      ToolbarItem(placement: .primaryAction) {
        Button {
          state.showsInspector.toggle()
        } label: {
          Label(state.showsInspector ? "Masquer le panneau" : "Afficher le panneau", systemImage: "sidebar.right")
        }
        .help(state.showsInspector ? "Masquer le panneau (⌥⌘I)" : "Afficher le panneau (⌥⌘I)")
      }
    }
  }

  private var subtitle: String {
    var parts: [String] = []
    if let client = item.card.distinctClient { parts.append(client) }
    if let step = state.stepLabel(item.card) { parts.append(step) }
    parts.append(item.live == .working ? "un agent travaille" : item.live == .waiting ? "t’attend"
                 : item.lastActivity.map { "actif " + AtelierText.relative($0, now: state.now, calendar: state.calendar) } ?? "au repos")
    return parts.joined(separator: " · ")
  }
}

func abbreviated(_ path: String) -> String {
  let home = FileManager.default.homeDirectoryForCurrentUser.path
  return path.hasPrefix(home + "/") ? "~" + path.dropFirst(home.count) : path
}
