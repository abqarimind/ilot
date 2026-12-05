import AppKit
import IlotCore

/// Menu Aide : les guides de l’Atelier, comme le menu Aide d’une app Apple. macOS y ajoute son champ de recherche, qui
/// trouve aussi les commandes des autres menus.
extension AtelierWindow {
  func installHelpMenu(in main: NSMenu) -> NSMenu {
    let holder = NSMenuItem()
    let help = NSMenu(title: "Aide")
    holder.submenu = help
    main.addItem(holder)

    let all = help.addItem(withTitle: GuideText.allGuides, action: #selector(showGuides), keyEquivalent: "?")
    all.target = self
    help.addItem(.separator())
    for (index, guide) in Guide.all.enumerated() {
      let entry = help.addItem(withTitle: guide.title, action: #selector(showGuide(_:)), keyEquivalent: "")
      entry.target = self
      entry.tag = index
    }
    return help
  }

  @objc private func showGuides() {
    controller.showGuide(nil)
  }

  @objc private func showGuide(_ sender: NSMenuItem) {
    guard Guide.all.indices.contains(sender.tag) else { return }
    controller.showGuide(Guide.all[sender.tag].id)
  }
}
