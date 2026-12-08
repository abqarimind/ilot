import Foundation

/// Une version écrite par points (« 1.10.2 »), comparée nombre par nombre : `1.10 > 1.9`, `1.0 == 1.0.0`.
public enum PackageVersion {
  /// `nil` si l’une manque ou ne se lit pas : on se fie alors aux empreintes.
  public static func compare(_ left: String?, _ right: String?) -> ComparisonResult? {
    guard let left = left.flatMap(numbers), let right = right.flatMap(numbers) else { return nil }
    for index in 0..<max(left.count, right.count) {
      let a = index < left.count ? left[index] : 0
      let b = index < right.count ? right[index] : 0
      if a != b { return a < b ? .orderedAscending : .orderedDescending }
    }
    return .orderedSame
  }

  /// « v1.2.0-beta » → [1, 2, 0] : les chiffres en tête de chaque morceau. `nil` si un morceau n’en a pas.
  private static func numbers(_ version: String) -> [Int]? {
    var text = version.trimmingCharacters(in: .whitespaces)
    if text.lowercased().hasPrefix("v") { text.removeFirst() }
    let parts = text.split(separator: ".", omittingEmptySubsequences: false).map { $0.prefix { $0.isASCII && $0.isNumber } }
    guard !parts.isEmpty, parts.allSatisfy({ !$0.isEmpty }) else { return nil }
    return parts.compactMap { Int($0) }
  }
}

/// Ce que ferait la mise à jour d’un paquet installé par une nouvelle version : fichier par fichier, d’après l’empreinte
/// de la version amont installée (la base), celle de ta copie et celle de la nouvelle version. Îlot n’écrase jamais un
/// fichier que tu as modifié, ne touche jamais un fichier que tu as ajouté, et n’ajoute jamais de code sans ton accord.
public struct PackageUpdatePlan: Equatable, Sendable {
  public enum Action: String, Equatable, Sendable {
    /// Rien à faire : ta copie est déjà la nouvelle version, ou rien n’a changé.
    case unchanged
    /// Ta copie était intacte : elle est remplacée par la nouvelle version.
    case replace
    /// Nouveau dans cette version : ajouté.
    case add
    /// Tu l’avais modifié, la nouvelle version n’y change rien : la tienne reste.
    case keepYours
    /// Tu l’avais modifié et la nouvelle version aussi : la tienne reste, la nouvelle est posée à côté.
    case compare
    /// Retiré de la nouvelle version : il reste chez toi, signalé.
    case removedUpstream
  }

  /// Un fichier du paquet, ancien ou nouveau. Les empreintes : `nil` quand le fichier manque.
  public struct File: Equatable, Sendable, Identifiable {
    public var path: String
    public var action: Action
    /// La skill dont il fait partie, et s’il est du code.
    public var skill: String?
    public var isCode: Bool
    public var base: String?
    public var yours: String?
    public var theirs: String?

    public var id: String { path }

    public init(path: String, action: Action, skill: String? = nil, isCode: Bool = false, base: String? = nil,
                yours: String? = nil, theirs: String? = nil) {
      self.path = path
      self.action = action
      self.skill = skill
      self.isCode = isCode
      self.base = base
      self.yours = yours
      self.theirs = theirs
    }

    /// Un fichier de code qui serait écrit (ajouté, remplacé ou posé pour comparer) : il lui faut ton accord.
    public var needsApproval: Bool {
      isCode && [.add, .replace, .compare].contains(action)
    }
  }

  /// Pourquoi ce paquet ne met pas à jour celui qui est installé.
  public enum Refusal: Equatable, Sendable {
    /// Un playbook simple, la base intégrée, ou un dossier qu’Îlot n’a pas installé porte ce nom.
    case exists(title: String)
    /// Le paquet installé vient d’autres auteurs.
    case otherAuthors(title: String)
    /// La version offerte est plus ancienne que l’installée.
    case older(title: String, installed: String, offered: String)
  }

  public enum Outcome: Equatable, Sendable {
    case update
    case upToDate
    case refused(Refusal)
  }

  public var title: String
  /// Le dossier du paquet installé.
  public var folder: URL
  public var installedVersion: String?
  public var offeredVersion: String?
  public var outcome: Outcome
  /// Par chemin ; ce que tu as ajouté toi-même n’y figure jamais.
  public var files: [File]
  /// Les skills (noms de dossier) dont du code serait ajouté ou changé : une case chacune, décochée par défaut.
  public var codeSkills: [String]
  /// Les fichiers du paquet qui ne se lisent plus : la mise à jour échouerait.
  var unreadable: [String] = []

  public init(title: String, folder: URL, installedVersion: String?, offeredVersion: String?, outcome: Outcome,
              files: [File] = [], codeSkills: [String] = []) {
    self.title = title
    self.folder = folder
    self.installedVersion = installedVersion
    self.offeredVersion = offeredVersion
    self.outcome = outcome
    self.files = files
    self.codeSkills = codeSkills
  }

  /// Ce qui arrive à un fichier. `base` : l’empreinte notée à l’installation (`nil` s’il n’existait pas, ou si le
  /// paquet a été installé avant les empreintes) ; `yours` : ta copie (`nil` si elle manque) ; `theirs` : la nouvelle.
  public static func decide(base: String?, yours: String?, theirs: String) -> Action {
    if yours == theirs { return .unchanged }
    guard let base else { return yours == nil ? .add : .compare }
    if theirs == base { return yours == base ? .unchanged : .keepYours }
    return yours == base ? .replace : .compare
  }

  /// Les fichiers qu’une mise à jour approuvée pour `approved` écrirait ou signalerait, sans ceux qui ne changent pas.
  public func changes(approved: Set<String>) -> [File] {
    files.filter { file in
      file.action != .unchanged && (!file.needsApproval || approved.contains(file.skill ?? ""))
    }
  }

  /// Compare le paquet installé dans `folder` (et sa fiche `record`) à `package`, lu depuis `root`.
  static func compute(folder: URL, record: PackageInstallRecord, package: PlaybookPackage,
                      root: URL) -> PackageUpdatePlan {
    let playbook = package.playbook
    var plan = PackageUpdatePlan(title: playbook.title, folder: folder, installedVersion: record.version,
                                 offeredVersion: playbook.version, outcome: .update, files: [], codeSkills: [])
    if let authors = record.authors, Set(authors.map(normalized)) != Set(playbook.authors.map(normalized)) {
      plan.outcome = .refused(.otherAuthors(title: playbook.title))
      return plan
    }
    let order = PackageVersion.compare(record.version, playbook.version)
    if order == .orderedDescending, let installed = record.version, let offered = playbook.version {
      plan.outcome = .refused(.older(title: playbook.title, installed: installed, offered: offered))
      return plan
    }

    let leftOut = Set(record.codeLeftOut)
    let skillOf = { (path: String) -> String? in
      let parts = path.split(separator: "/")
      return parts.count > 2 && parts[0] == "skills" ? String(parts[1]) : nil
    }
    var offered: Set<String> = []
    for path in PlaybookLibrary.copyList(package, root: root, approved: Set(package.skills.map(\.slug))).paths {
      let skill = skillOf(path)
      let isCode = skill != nil && PackageSkill.isCode(
        path, executable: FileManager.default.isExecutableFile(atPath: root.appendingPathComponent(path).path))
      // Le code d’une skill installée sans son code reste dehors.
      if isCode, let skill, leftOut.contains(skill) { continue }
      guard let theirs = PackageLock.digest(of: root.appendingPathComponent(path)) else {
        plan.unreadable.append(path)
        continue
      }
      offered.insert(path)
      let base = record.files?[path]
      let yours = PackageLock.digest(of: folder.appendingPathComponent(path))
      plan.files.append(File(path: path, action: decide(base: base, yours: yours, theirs: theirs), skill: skill,
                             isCode: isCode, base: base, yours: yours, theirs: theirs))
    }
    for (path, base) in record.files ?? [:] where !offered.contains(path) {
      let yours = PackageLock.digest(of: folder.appendingPathComponent(path))
      guard yours != nil else { continue }
      plan.files.append(File(path: path, action: .removedUpstream, skill: skillOf(path), isCode: false, base: base,
                             yours: yours, theirs: nil))
    }
    plan.files.sort { $0.path < $1.path }
    plan.codeSkills = Set(plan.files.filter(\.needsApproval).compactMap(\.skill)).sorted()
    let differs = plan.files.contains { $0.action != .unchanged && $0.action != .keepYours }
    if !differs && order != .orderedAscending { plan.outcome = .upToDate }
    return plan
  }

  private static func normalized(_ author: String) -> String {
    author.trimmingCharacters(in: .whitespaces).lowercased()
  }
}
