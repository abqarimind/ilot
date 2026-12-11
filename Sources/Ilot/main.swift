import AppKit
import Carbon.HIToolbox
import Foundation
import IlotCore
import os
import SwiftUI

#if DEBUG
// Captures de revue : avant tout accès aux fichiers de l’app (DESIGN_SPEC.md § 8).
if let folder = ProcessInfo.processInfo.environment["ILOT_SNAPSHOTS"] { ReviewSnapshots.run(into: folder) }
#endif

let files = IlotFiles.standard

if CommandLine.arguments.contains("--install-hooks") { exit(HookSetup.run(install: true, support: files.support)) }
if CommandLine.arguments.contains("--uninstall-hooks") { exit(HookSetup.run(install: false, support: files.support)) }

/// `ILOT_NOTIFIER=log` : les notifications vont dans le journal système au lieu de s’afficher (essais).
struct LogNotifier: UserNotifier {
  func notify(title: String, body: String) {
    Logger(subsystem: "fr.lerouage.ilot", category: "notification").notice("\(title, privacy: .public) — \(body, privacy: .public)")
  }
}

let notifier: any UserNotifier = ProcessInfo.processInfo.environment["ILOT_NOTIFIER"] == "log" ? LogNotifier() : OsascriptNotifier()

let app = NSApplication.shared
app.setActivationPolicy(.accessory)

let model = AppModel(files: files, notifier: notifier)
let atelier = AtelierWindow(controller: AtelierController(model: model, files: files))
let appDelegate = AppDelegate(reopen: { atelier.show() }, open: { atelier.openPackages($0) }, terminate: {
  atelier.commitEdits()
  model.willTerminate()
})
app.delegate = appDelegate
atelier.installMenu()
let panel = NotchPanel.make(rootView: IslandView(model: model))
model.notchSize = panel.notchSize

let pointer = PointerTracker(panel: panel, model: model)

/// Revérifie après chaque changement de taille visée (nouvel état, ouverture, fermeture, contexte).
func observeMetrics() {
  withObservationTracking {
    _ = model.metrics
  } onChange: {
    // `onChange` part avant l'écriture : on relit la nouvelle valeur au tour suivant.
    Task { @MainActor in
      pointer.update()
      observeMetrics()
    }
  }
}

/// Hors séance, le panneau est retiré de l’écran.
func showPanelIfNeeded() {
  if model.panelVisible {
    if !panel.isVisible { panel.orderFrontRegardless() }
  } else if panel.isVisible {
    panel.orderOut(nil)
  }
}

func observeVisibility() {
  withObservationTracking {
    _ = model.panelVisible
  } onChange: {
    Task { @MainActor in
      showPanelIfNeeded()
      pointer.update()
      observeVisibility()
    }
  }
}

let mouseEvents: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged]
let globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: mouseEvents) { _ in
  MainActor.assumeIsolated { pointer.update() }
}
let localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: mouseEvents) { event in
  MainActor.assumeIsolated { pointer.update() }
  return event
}

model.onTick = { pointer.update() }
// Nouveau bureau : l’îlot, posé sur tous les bureaux, n’a qu’à relire le pointeur.
model.onSpaceChange = { pointer.update() }

/// Balayage horizontal à deux doigts sur l’îlot : la session voisine qui t’attend passe devant. Un geste, un pas ;
/// l’élan du trackpad est ignoré.
final class SwipeTracker {
  private var accumulated: CGFloat = 0
  private var fired = false
  static let threshold: CGFloat = 36

  struct Scroll: Sendable {
    var dx: CGFloat
    var dy: CGFloat
    var phase: NSEvent.Phase
    var momentum: NSEvent.Phase
  }

  func handle(_ event: Scroll, model: AppModel) -> Bool {
    // Molette ouverte : le défilement règle la durée, il ne change pas de session.
    guard model.pointerOnCard, !model.dialOpen, model.waitingIDs.count > 1, event.momentum.isEmpty,
          abs(event.dx) > abs(event.dy) || accumulated != 0 else { return false }
    if event.phase.contains(.began) {
      accumulated = 0
      fired = false
    }
    accumulated += event.dx
    if !fired, abs(accumulated) >= Self.threshold {
      fired = true
      // Doigts vers la gauche : la session suivante arrive de la droite.
      model.cycleFocus(accumulated < 0 ? 1 : -1)
    }
    if event.phase.contains(.ended) || event.phase.contains(.cancelled) {
      accumulated = 0
      fired = false
    }
    return true
  }
}

let swipe = SwipeTracker()
let scrollMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { event in
  let scroll = SwipeTracker.Scroll(dx: event.scrollingDeltaX, dy: event.scrollingDeltaY, phase: event.phase,
                                   momentum: event.momentumPhase)
  let handled = MainActor.assumeIsolated { swipe.handle(scroll, model: model) }
  return handled ? nil : event
}
model.start()
// Après le rejeu du spool : la première découverte voit aussi les projets apparus dans les évènements de la nuit.
atelier.prepare()
observeMetrics()
observeVisibility()
showPanelIfNeeded()
pointer.update()

// ⌃⌥Espace : reprendre la session qui attend. Action clavier, donc sans animation ; le changement d’app qui suit
// ne s’anime pas non plus (cause `.frontmost`).
let resumeKey = HotKey(keyCode: kVK_Space, modifiers: controlKey | optionKey) {
  model.resume(animated: false)
}

// ⌃⌥S : démarrer une séance jusqu’à la fin proposée, ou terminer la séance en cours.
let seanceKey = HotKey(keyCode: kVK_ANSI_S, modifiers: controlKey | optionKey) {
  model.toggleSeance()
}

// ⌃⌥A : ouvrir l’Atelier, ou le fermer s’il est devant.
let atelierKey = HotKey(keyCode: kVK_ANSI_A, modifiers: controlKey | optionKey) {
  atelier.toggle()
}

// L’Atelier s’ouvre au lancement (`ILOT_ATELIER_AT_LAUNCH=0` pour les essais en arrière-plan), une fois la boucle lancée.
if ProcessInfo.processInfo.environment["ILOT_ATELIER_AT_LAUNCH"] != "0" {
  DispatchQueue.main.async { atelier.show() }
}

NotificationCenter.default.addObserver(
  forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
) { _ in
  MainActor.assumeIsolated {
    panel.reposition()
    model.notchSize = panel.notchSize
    pointer.update()
  }
}

app.run()
