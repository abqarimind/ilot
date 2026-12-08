import CryptoKit
import Foundation

/// Ce qu’Îlot garde d’un paquet installé pour le mettre à jour sans rien perdre : l’empreinte de chaque fichier copié
/// (dans `.ilot-install.json`) et une copie intacte de ces fichiers (dans `.ilot-origine/`). Les dossiers cachés
/// `.ilot-*` ne comptent jamais comme une partie du paquet.
public enum PackageLock {
  /// La copie intacte de la version amont installée.
  public static let originFolder = ".ilot-origine"
  /// La nouvelle version d’un fichier que tu avais modifié, posée là pour comparer.
  public static let proposedFolder = ".ilot-proposee"

  /// Un nom réservé à Îlot : ignoré à la lecture d’un paquet.
  static func isReserved(_ name: String) -> Bool {
    name.hasPrefix(".ilot-")
  }

  /// L’empreinte SHA-256 d’un fichier ordinaire, en hexadécimal minuscule ; `nil` s’il manque, est un lien ou ne se lit
  /// pas.
  public static func digest(of file: URL) -> String? {
    guard (try? FileManager.default.attributesOfItem(atPath: file.path))?[.type] as? FileAttributeType == .typeRegular,
          let data = try? Data(contentsOf: file) else { return nil }
    return digest(of: data)
  }

  /// L’empreinte SHA-256 d’un contenu, en hexadécimal minuscule.
  public static func digest(of data: Data) -> String {
    SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
  }

  /// Les empreintes des fichiers `paths` (relatifs à `root`) ; un fichier illisible n’y figure pas.
  static func digests(of paths: [String], in root: URL) -> [String: String] {
    var result: [String: String] = [:]
    for path in paths {
      if let digest = digest(of: root.appendingPathComponent(path)) { result[path] = digest }
    }
    return result
  }
}

/// Ce qu’Îlot note dans `.ilot-install.json`, à la racine du paquet installé : la version, la provenance, le jour, les
/// skills dont le code a été laissé de côté, les auteurs et l’empreinte de chaque fichier de la version amont. Les deux
/// derniers manquent dans un fichier écrit avant les mises à jour : il se lit quand même.
public struct PackageInstallRecord: Codable, Equatable, Sendable {
  public static let fileName = ".ilot-install.json"

  public var version: String?
  public var origin: PackageOrigin?
  public var installedAt: Date
  /// Les noms de dossier des skills installées sans leur code.
  public var codeLeftOut: [String]
  /// Chemin relatif → empreinte SHA-256 de la version amont : la base des comparaisons d’une mise à jour.
  public var files: [String: String]?
  /// Les auteurs du paquet installé : un paquet d’autres auteurs ne le met pas à jour.
  public var authors: [String]?

  public init(version: String?, origin: PackageOrigin?, installedAt: Date, codeLeftOut: [String],
              files: [String: String]? = nil, authors: [String]? = nil) {
    self.version = version
    self.origin = origin
    self.installedAt = installedAt
    self.codeLeftOut = codeLeftOut
    self.files = files
    self.authors = authors
  }

  /// Le fichier d’un paquet installé ; `nil` s’il manque ou ne se lit pas.
  public static func read(from folder: URL) -> PackageInstallRecord? {
    guard let data = try? Data(contentsOf: folder.appendingPathComponent(fileName)) else { return nil }
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    return try? decoder.decode(PackageInstallRecord.self, from: data)
  }

  func data() throws -> Data {
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    return try encoder.encode(self)
  }
}
