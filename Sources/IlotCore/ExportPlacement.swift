import Foundation

/// Un fichier d’un export : un texte écrit par Îlot, ou la copie d’un fichier du paquet (chemin relatif à sa racine).
public enum ExportFile: Equatable, Sendable {
  case text(String)
  case copy(String)
}

/// Où et comment un export s’écrit : sous un nom libre (« marque », « marque-2 »…), d’abord dans un dossier caché
/// voisin, renommé à la fin. Un export est là en entier, ou pas du tout ; rien n’est jamais écrasé.
enum ExportPlacement {
  /// Le premier nom libre dans `folder` : « marque.plbk », puis « marque-2.plbk », « marque-3.plbk »… Un lien, même
  /// cassé, occupe son nom.
  static func available(_ name: String, extension ext: String? = nil, in folder: URL) -> URL {
    var index = 1
    while true {
      let base = index == 1 ? name : "\(name)-\(index)"
      let url = folder.appendingPathComponent(ext.map { base + "." + $0 } ?? base)
      if (try? FileManager.default.attributesOfItem(atPath: url.path)) == nil { return url }
      index += 1
    }
  }

  /// Fabrique l’export dans un élément caché de `folder` (`build` le crée, et reçoit le nom final), puis le renomme
  /// sous le premier nom libre. Rend l’élément final.
  static func place(in folder: URL, name: String, extension ext: String? = nil,
                    build: (_ hidden: URL, _ finalName: String) throws -> Void) throws(PlaybookExportError) -> URL {
    let manager = FileManager.default
    let hidden = folder.appendingPathComponent(".\(name).export-\(UUID().uuidString)")
    defer { try? manager.removeItem(at: hidden) }
    do {
      try manager.createDirectory(at: folder, withIntermediateDirectories: true)
      let target = available(name, extension: ext, in: folder)
      try build(hidden, target.lastPathComponent)
      // `moveItem` refuse une destination qui existe : rien n’est écrasé, même si elle vient d’apparaître.
      try manager.moveItem(at: hidden, to: target)
      return target
    } catch {
      throw .failed
    }
  }

  /// Écrit les fichiers d’un export dans `folder` (créé) : les textes en UTF-8, les copies depuis `root`, fichiers
  /// ordinaires seulement. Un lien n’est jamais suivi.
  static func write(_ files: [String: ExportFile], from root: URL, into folder: URL) throws {
    let manager = FileManager.default
    try manager.createDirectory(at: folder, withIntermediateDirectories: true)
    for (path, file) in files.sorted(by: { $0.key < $1.key }) {
      guard !PackageArchive.isUnsafe(path) else { throw PlaybookExportError.failed }
      let destination = folder.appendingPathComponent(path)
      try manager.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
      switch file {
      case .text(let text):
        try Data(text.utf8).write(to: destination)
      case .copy(let source):
        let url = root.appendingPathComponent(source)
        guard (try manager.attributesOfItem(atPath: url.path))[.type] as? FileAttributeType == .typeRegular
        else { throw PlaybookExportError.failed }
        try manager.copyItem(at: url, to: destination)
      }
    }
  }
}
