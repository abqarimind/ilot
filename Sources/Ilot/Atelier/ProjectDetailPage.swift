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
      ToolbarItemGroup(placement: .primaryAction) {
        if let latest = item.sessions.first {
          Button {
            state.actions?.openDesktopSession(latest)
          } label: {
            Label("Reprendre", systemImage: "arrow.up.forward.app")
          }
          .help("Reprendre la dernière session dans Claude")
        }
        Button {
          state.showsInspector = true
          state.actions?.requestProjectReview(root: item.card.root)
        } label: {
          Label("Où on en est", systemImage: "text.magnifyingglass")
        }
        .help("Faire le point du projet avec l’IA")
        Menu {
          ProjectMenu(state: state, item: item)
        } label: {
          Label("Plus", systemImage: "ellipsis.circle")
        }
        .help("Plus d’actions")
        Button {
          state.showsInspector.toggle()
        } label: {
          Label("Panneau", systemImage: "sidebar.right")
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
