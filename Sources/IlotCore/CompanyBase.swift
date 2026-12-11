import Foundation

/// La base de l’entreprise : un dossier à l’utilisateur, qu’il choisit, où Îlot écrit en Markdown ce qui fait la
/// mémoire de l’entreprise (playbooks, décisions, leçons, rapports du matin). Îlot crée ce qui manque et n’écrase
/// jamais rien : un dossier déjà rempli garde tout.
public struct CompanyBase: Equatable, Sendable {
  public let root: URL

  public init(root: URL) {
    self.root = root
  }

  /// Les dossiers de la base, dans l’ordre du `LISEZ-MOI.md`.
  public static let folders = ["playbooks", "skills", "logos", "postes", "decisions", "lecons", "rapports"]
  public static let readmeName = "LISEZ-MOI.md"
  public static let gitignoreName = ".gitignore"
  public static let gitignoreText = ".DS_Store\n"
  /// Le nom de la base proposée dans Documents.
  public static let proposedName = "Mon entreprise"

  /// Tes playbooks (`.md`) et les paquets installés.
  public var playbooks: URL { folder("playbooks") }
  /// Les savoir-faire que l’agent refait seul, un dossier `<nom>/SKILL.md` chacun (format Agent Skills).
  public var skills: URL { folder("skills") }
  /// Les logos des outils et des modèles, un fichier par slug (`fal-ai.png`) : l’affiche des playbooks les montre.
  public var logos: URL { folder("logos") }
  /// Les fiches de poste de l’entreprise.
  public var postes: URL { folder("postes") }
  /// Un fichier par mois : chaque décision prise à une porte, avec son motif.
  public var decisions: URL { folder("decisions") }
  /// Un fichier par mois : la leçon de chaque fin de cycle.
  public var lecons: URL { folder("lecons") }
  /// Un fichier par jour : le rapport du matin.
  public var rapports: URL { folder("rapports") }
  public var readme: URL { root.appendingPathComponent(Self.readmeName) }
  public var gitignore: URL { root.appendingPathComponent(Self.gitignoreName) }

  /// Le chemin d’un fichier de la base, relatif à sa racine (« playbooks/marque ») ; `nil` hors de la base.
  public func relativePath(of url: URL) -> String? {
    let rootPath = root.standardizedFileURL.path
    let path = url.standardizedFileURL.path
    guard path.hasPrefix(rootPath + "/") else { return nil }
    return String(path.dropFirst(rootPath.count + 1))
  }

  private func folder(_ name: String) -> URL { root.appendingPathComponent(name, isDirectory: true) }

  /// « Mon entreprise » dans le dossier Documents donné.
  public static func proposed(in documents: URL) -> CompanyBase {
    CompanyBase(root: documents.appendingPathComponent(proposedName, isDirectory: true))
  }

  /// La base enregistrée dans les préférences, si son dossier existe encore ; `nil` sans chemin ou sans dossier (un
  /// disque débranché) : Îlot marche alors comme sans base.
  public static func existing(path: String?) -> CompanyBase? {
    guard let path, !path.isEmpty else { return nil }
    var isFolder: ObjCBool = false
    guard FileManager.default.fileExists(atPath: path, isDirectory: &isFolder), isFolder.boolValue else { return nil }
    return CompanyBase(root: URL(fileURLWithPath: path, isDirectory: true))
  }

  public enum PrepareError: Error, Equatable {
    /// Un fichier occupe la place d’un dossier de la base : rien n’y est touché.
    case notAFolder(String)
    case writeFailed(String)
  }

  /// Crée le dossier, l’arborescence, le `LISEZ-MOI.md` et le `.gitignore` s’ils manquent. Ne remplace jamais un
  /// fichier. Rend les chemins (relatifs à la base) des fichiers écrits, à commiter.
  @discardableResult
  public func prepare() throws(PrepareError) -> [String] {
    let manager = FileManager.default
    for name in [""] + Self.folders {
      let url = name.isEmpty ? root : folder(name)
      var isFolder: ObjCBool = false
      if manager.fileExists(atPath: url.path, isDirectory: &isFolder) {
        guard isFolder.boolValue else { throw .notAFolder(name) }
        continue
      }
      do {
        try manager.createDirectory(at: url, withIntermediateDirectories: true)
      } catch {
        throw .writeFailed(name)
      }
    }
    var written: [String] = []
    for (name, text) in [(Self.readmeName, Self.readmeText), (Self.gitignoreName, Self.gitignoreText)] {
      let url = root.appendingPathComponent(name)
      // `attributesOfItem` voit aussi un lien cassé : il n’est pas remplacé non plus.
      guard (try? manager.attributesOfItem(atPath: url.path)) == nil else { continue }
      do {
        try Data(text.utf8).write(to: url, options: .withoutOverwriting)
      } catch {
        throw .writeFailed(name)
      }
      written.append(name)
    }
    return written
  }

  /// Le `LISEZ-MOI.md` écrit à la création : ce qu’est ce dossier, ce qu’Îlot y écrit, et l’historique.
  public static let readmeText = """
    # La base de ton entreprise

    Ce dossier est à toi. Îlot y écrit en Markdown ce qui fait la mémoire de ton entreprise : tu peux l’ouvrir, le \
    lire, le corriger, le sauvegarder ou le partager avec un associé.

    ## Ce qu’il contient

    - `playbooks/` : tes playbooks et les paquets que tu as installés.
    - `skills/` : tes savoir-faire, ce qu’un agent sait refaire seul, un dossier par skill.
    - `logos/` : les logos de tes outils et de tes modèles (`fal-ai.png`, `opus-5-5.svg`), montrés sur l’affiche des \
    playbooks.
    - `postes/` : les fiches de poste de l’entreprise.
    - `decisions/` : un fichier par mois, chaque décision prise à une porte, avec son motif.
    - `lecons/` : un fichier par mois, ce que tu retiens de chaque fin de cycle.
    - `rapports/` : un fichier par jour, le rapport du matin.

    ## Ce qu’Îlot y fait

    Îlot n’écrit que dans ces dossiers. Quand il écrit un fichier, il en fait un commit git qui ne contient que ce \
    fichier : ton travail en cours n’est jamais emporté. Chaque changement est noté, tu peux revenir en arrière.

    Îlot ne pousse jamais rien, ne tire jamais rien et ne change jamais de branche. Rien ne quitte ton Mac : le \
    partage, avec git ou ton outil de sauvegarde, reste ton geste.

    """
}

public extension IlotFiles {
  /// Où se lisent et s’écrivent les playbooks : dans la base quand elle existe, sinon dans le dossier d’Îlot.
  func playbookFolder(base: CompanyBase?) -> URL {
    base?.playbooks ?? playbooks
  }

  /// Où s’écrivent les skills décortiquées d’une session : dans la base quand elle existe, sinon dans le dossier d’Îlot.
  func skillFolder(base: CompanyBase?) -> URL {
    base?.skills ?? support.appendingPathComponent("skills", isDirectory: true)
  }
}
