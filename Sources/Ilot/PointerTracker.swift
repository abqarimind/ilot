import AppKit
import IlotCore

/// Survol déterministe, sans `onHover` : le pointeur est-il sur la tige ou la carte de l’îlot ?
/// Partout ailleurs, et toujours dans la barre des menus à côté de l’encoche, le panneau laisse passer les clics.
final class PointerTracker {
  /// Au-delà, le pointeur ne fait que passer : l’ouverture attend 90 ms.
  static let flyOverSpeed: CGFloat = 900
  /// L’aperçu du calme s’ouvre sur l’encoche élargie de 8 pt.
  static let peekMargin: CGFloat = 8

  private let panel: NotchPanel
  private let model: AppModel
  private var inside = false
  /// Garde l’ancienne forme le temps de la fermeture : on rattrape l’îlot là où il est encore affiché.
  private var hitZone = HitZone()
  private var speed = PointerSpeed()

  init(panel: NotchPanel, model: AppModel) {
    self.panel = panel
    self.model = model
  }

  func update() {
    // Hors séance, le panneau n’est pas à l’écran : il ne prend jamais le pointeur.
    guard model.panelVisible else {
      if !panel.ignoresMouseEvents { panel.ignoresMouseEvents = true }
      if inside {
        inside = false
        model.hover(false)
      }
      return
    }
    let notch = model.notchSize
    let location = NSEvent.mouseLocation
    let now = ProcessInfo.processInfo.systemUptime
    let pointerSpeed = speed.record(location, at: now)
    let calm = if case .calm = model.state { true } else { false }
    // Au calme, l’aperçu suit l’encoche, barre des menus visible ; il ne prend jamais le clic.
    if calm, !model.context.menuBarHidden {
      let notchRect = CGRect(x: panel.frame.midX - notch.width / 2, y: panel.frame.maxY - notch.height,
                             width: notch.width, height: notch.height)
      model.peek(notchRect.insetBy(dx: -Self.peekMargin, dy: -Self.peekMargin).contains(location))
    } else {
      model.peek(false)
    }
    // Les oreilles du calme laissent toujours passer le pointeur ; le bandeau plein écran, lui, s’ouvre au survol.
    let target = calm ? [] : NotchLayout.hitRects(panelFrame: panel.frame, metrics: model.metrics, notchHeight: notch.height)
    let active = hitZone.zone(for: target, now: now)
    // Quelques points de marge une fois dedans, pas de clignotement sur le bord ; jamais en largeur dans la barre des menus.
    let zone = inside
      ? active.map { $0.width > notch.width ? $0.insetBy(dx: -4, dy: -4) : $0.insetBy(dx: 0, dy: -4) }
      : active
    let isInside = zone.contains { $0.contains(location) }
    if panel.ignoresMouseEvents == isInside { panel.ignoresMouseEvents = !isInside }
    if isInside != inside {
      inside = isInside
      model.hover(isInside, fast: pointerSpeed > Self.flyOverSpeed)
    }
    // Plein écran : le pointeur en haut de l’écran, ailleurs que sur l’îlot, fait descendre la barre des menus pour
    // s’en servir ; l’îlot s’efface le temps qu’elle reste là.
    let screen = panel.screen?.frame ?? panel.frame
    model.pointerAtScreenTop(!isInside && location.y >= screen.maxY - (notch.height + 2)
      && location.x >= screen.minX && location.x <= screen.maxX)
  }
}
