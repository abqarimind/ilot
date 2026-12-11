import AppKit
import IlotCore
import os

/// Les Réglages, les guides, les liens et le catalogue : des gestes qui passent à `SettingsActions` et à
/// `CatalogActions`, ou ouvrent ailleurs (une session Claude Desktop, un dossier, une page).
extension AtelierController {
  func savePreferences(_ preferences: Preferences) {
    settings.save(preferences)
    // « Mes marques » a pu changer : les fiches non tranchées changent de côté.
    if refreshAudiences() {
      saveStore()
      refresh()
    }
  }
  func addWorkApp() { settings.addWorkApp() }
  func installHooks() { settings.installHooks() }
  func removeHooks() { settings.removeHooks() }
  func setLaunchAtLogin(_ enabled: Bool) { settings.setLaunchAtLogin(enabled) }
  func openLoginItemsSettings() { settings.openLoginItemsSettings() }
  func settingsAppeared() {
    settings.readStatus()
    base.refresh()
  }

  func showGuide(_ id: GuideID?) {
    state.open(guide: id)
    presentAtelier?()
  }

  func openLink(_ url: URL) {
    // Les fiches ne gardent que des liens https ; rien d’autre ne s’ouvre d’ici.
    guard url.scheme?.lowercased() == "https" else { return }
    NSWorkspace.shared.open(url)
  }

  func mark(entry id: String, as mark: CatalogMark?) { catalogue.mark(entry: id, as: mark) }
  func saveRanking(_ ranking: CatalogRanking) { catalogue.saveRanking(ranking) }
  func setCatalogModel(_ id: String?) { catalogue.setCatalogModel(id) }
  func allowEnvironment(_ allowed: Bool) { catalogue.allowEnvironment(allowed) }

  func showSettings(_ pane: SettingsPane) {
    UserDefaults.standard.set(pane.rawValue, forKey: SettingsPage.paneKey)
    presentSettings?()
  }

  func openDesktopSession(_ session: DesktopSession) {
    guard let url = session.resumeURL else { return }
    NSWorkspace.shared.open(url)
  }

  func revealFolder(_ path: String) {
    NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
  }

  /// Les réponses de l’IA de plus de 30 jours, effacées hors de l’acteur principal.
  func pruneAICache() {
    let cache = AICache(directory: files.aiCache)
    Task {
      let removed = await AtelierRefresh.prune(cache)
      if removed > 0 {
        Logger(subsystem: "fr.lerouage.ilot", category: "atelier")
          .info("Réponses de l’IA effacées (plus de 30 jours) : \(removed)")
      }
    }
  }
}
