import AppKit
import IlotCore
import SwiftUI

final class NotchPanel: NSPanel {
  private(set) var notchSize = CGSize(width: 185, height: 32)
  /// Taille fixe du panneau pour l’encoche courante (voir `IslandMetrics.canvas`).
  private var canvas: CGSize { IslandMetrics.canvas(notch: notchSize) }

  static func make(rootView: some View) -> NotchPanel {
    let panel = NotchPanel(
      contentRect: NSRect(origin: .zero, size: IslandMetrics.canvas(notch: CGSize(width: 185, height: 32))),
      styleMask: [.borderless, .nonactivatingPanel],
      backing: .buffered,
      defer: false)
    panel.level = .statusBar + 1
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = false
    panel.hidesOnDeactivate = false
    // Masquer l’app (à la fermeture de l’Atelier) ne masque pas l’îlot.
    panel.canHide = false
    panel.isMovable = false
    // Sur tous les bureaux, immobile : pendant le balayage à trois doigts il reste posé sur l’encoche, comme
    // l’encoche elle-même, au lieu de glisser avec un bureau. Il accompagne aussi les apps en plein écran.
    panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
    // Transparent aux clics par défaut : seul le pointeur au-dessus de l'îlot rend le panneau cliquable (voir main.swift).
    panel.ignoresMouseEvents = true
    panel.acceptsMouseMovedEvents = true
    let host = NSHostingView(rootView: rootView)
    // Le contenu ne redimensionne jamais le panneau : sa taille et sa position restent celles de l’encoche.
    host.sizingOptions = []
    host.frame = NSRect(origin: .zero, size: panel.frame.size)
    host.autoresizingMask = [.width, .height]
    // Quand le panneau accepte la souris, ses déplacements doivent passer par la file de l'app (moniteur local).
    host.addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .activeAlways, .inVisibleRect], owner: host, userInfo: nil))
    panel.contentView = host
    panel.reposition()
    return panel
  }

  override var canBecomeKey: Bool { false }
  override var canBecomeMain: Bool { false }

  /// Replace le panneau sur l'écran à encoche (ou l'écran principal à défaut).
  func reposition() {
    guard let screen = NSScreen.screens.first(where: { $0.safeAreaInsets.top > 0 }) ?? NSScreen.main else { return }
    let notch = NotchLayout.notch(
      screenFrame: screen.frame,
      auxLeft: screen.auxiliaryTopLeftArea,
      auxRight: screen.auxiliaryTopRightArea,
      safeTop: screen.safeAreaInsets.top)
    notchSize = notch.size
    setFrame(NotchLayout.panelFrame(notch: notch, canvas: canvas), display: true)
  }
}
