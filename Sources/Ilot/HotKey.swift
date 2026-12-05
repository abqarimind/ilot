import AppKit
import Carbon.HIToolbox
import os

private let log = Logger(subsystem: "fr.lerouage.ilot", category: "raccourci")

/// Raccourci global via Carbon : ne demande aucune permission d'accessibilité.
/// Chaque raccourci a son identifiant : un gestionnaire ne répond qu’au sien et laisse passer les autres.
final class HotKey {
  fileprivate static let signature = OSType(0x494C_4F54)
  private static var nextID: UInt32 = 1

  private var hotKeyRef: EventHotKeyRef?
  private var handlerRef: EventHandlerRef?
  fileprivate let id: UInt32
  fileprivate let action: () -> Void

  init(keyCode: Int, modifiers: Int, action: @escaping () -> Void) {
    self.action = action
    id = Self.nextID
    Self.nextID += 1
    var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    let installed = InstallEventHandler(
      GetApplicationEventTarget(), hotKeyHandler, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), &handlerRef)
    if installed != noErr {
      log.error("Raccourci inactif, InstallEventHandler a échoué : OSStatus \(installed, privacy: .public)")
      return
    }
    let hotKeyID = EventHotKeyID(signature: Self.signature, id: id)
    let registered = RegisterEventHotKey(UInt32(keyCode), UInt32(modifiers), hotKeyID, GetApplicationEventTarget(), 0, &hotKeyRef)
    if registered != noErr {
      // Typiquement eventHotKeyExistsErr (-9878) : la combinaison est déjà prise par une autre app.
      log.error("Raccourci inactif, RegisterEventHotKey a échoué : OSStatus \(registered, privacy: .public)")
    }
  }
}

private nonisolated func hotKeyHandler(_ call: EventHandlerCallRef?, _ event: EventRef?, _ userData: UnsafeMutableRawPointer?) -> OSStatus {
  guard let userData, let event else { return OSStatus(eventNotHandledErr) }
  var pressed = EventHotKeyID()
  let status = GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                 nil, MemoryLayout<EventHotKeyID>.size, nil, &pressed)
  guard status == noErr else { return OSStatus(eventNotHandledErr) }
  let signature = pressed.signature
  let pressedID = pressed.id
  // La référence (isolée au MainActor, donc Sendable) est résolue avant d'entrer sur l'acteur : le pointeur brut n'y passe pas.
  let hotKey = Unmanaged<HotKey>.fromOpaque(userData).takeUnretainedValue()
  let handled = MainActor.assumeIsolated { () -> Bool in
    guard signature == HotKey.signature, pressedID == hotKey.id else { return false }
    hotKey.action()
    return true
  }
  // Pas le nôtre : le gestionnaire suivant (un autre raccourci d’Îlot) le reçoit.
  return handled ? noErr : OSStatus(eventNotHandledErr)
}
