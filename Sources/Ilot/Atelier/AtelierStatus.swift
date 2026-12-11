/// Ce que les Réglages disent des hooks et de l’ouverture à la connexion.
enum HookState: Equatable {
  case installed
  case partial
  case absent
  case unreadable

  /// Tout sauf « installés » demande un regard : Îlot ne voit pas, ou mal, tes agents.
  var needsAttention: Bool { self != .installed }
}

enum LoginState: Equatable {
  case disabled
  case enabled
  /// Inscrite, mais macOS attend ton accord dans Réglages Système.
  case requiresApproval
  /// L’inscription a échoué : la raison, telle quelle.
  case unavailable(String)
}
