import Foundation

/// D’où vient un fichier, d’après ce que macOS note quand il arrive par le réseau (la « quarantaine ») : l’app qui l’a
/// reçu, et l’hôte d’où il vient. Seul l’hôte est gardé : jamais le chemin ni les paramètres d’une adresse.
public struct PackageOrigin: Codable, Equatable, Sendable {
  /// « Safari », « Messages »…
  public var agent: String?
  /// « exemple.fr », sans « www. ».
  public var host: String?

  public init(agent: String?, host: String?) {
    self.agent = agent
    self.host = host
  }

  /// Lit les métadonnées de quarantaine (`URLResourceKey.quarantinePropertiesKey`). L’hôte vient de l’adresse de la
  /// page d’origine, sinon de celle du fichier. `nil` quand macOS ne dit ni l’un ni l’autre.
  public init?(quarantine: [String: Any]?) {
    guard let quarantine else { return nil }
    let agent = (quarantine["LSQuarantineAgentName"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
    let host = Self.host(quarantine["LSQuarantineOriginURL"]) ?? Self.host(quarantine["LSQuarantineDataURL"])
    let named = agent?.isEmpty == false ? agent : nil
    guard named != nil || host != nil else { return nil }
    self.init(agent: named, host: host)
  }

  /// La provenance d’un fichier sur le disque ; `nil` pour un fichier créé ici.
  public static func read(_ file: URL) -> PackageOrigin? {
    PackageOrigin(quarantine: (try? file.resourceValues(forKeys: [.quarantinePropertiesKey]))?.quarantineProperties)
  }

  /// Une adresse donnée en `URL` ou en texte ; seulement son hôte, en minuscules, sans « www. ».
  private static func host(_ value: Any?) -> String? {
    let url = (value as? URL) ?? (value as? String).flatMap(URL.init(string:))
    guard var host = url?.host(percentEncoded: false)?.lowercased(), !host.isEmpty else { return nil }
    if host.hasPrefix("www."), host.count > 4 { host.removeFirst(4) }
    return host
  }
}
