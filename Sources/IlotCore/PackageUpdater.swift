import Foundation

public extension PlaybookLibrary {
  /// Ce que ferait `package` (lu depuis `root`) au playbook installé du même identifiant ; `nil` si aucun ne porte cet
  /// identifiant (c’est une installation). Un playbook `.md`, la base intégrée ou un dossier sans `.ilot-install.json`
  /// ne sont jamais mis à jour par un paquet.
  func updatePlan(for package: PlaybookPackage, from root: URL) -> PackageUpdatePlan? {
    let id = package.playbook.id
    guard !id.isEmpty, isTaken(id) else { return nil }
    let title = package.playbook.title
    guard !Playbook.defaults.contains(where: { $0.id == id }), let location = location(of: id), location != file(id),
          let record = PackageInstallRecord.read(from: location.deletingLastPathComponent()) else {
      return PackageUpdatePlan(title: title, folder: directory.appendingPathComponent(id, isDirectory: true),
                               installedVersion: nil, offeredVersion: package.playbook.version,
                               outcome: .refused(.exists(title: title)), files: [], codeSkills: [])
    }
    return PackageUpdatePlan.compute(folder: location.deletingLastPathComponent(), record: record, package: package,
                                     root: root)
  }

  /// Met à jour le paquet installé par `package`, lu depuis `root`, d’après son plan recalculé ici. Le code nouveau ou
  /// changé d’une skill absente de `approvedCodeSkills` n’est pas écrit. Tout se prépare dans une copie cachée du
  /// dossier, échangée à la fin : la mise à jour se fait en entier ou pas du tout. Ensuite, la fiche porte la nouvelle
  /// version et ses empreintes, et `.ilot-origine/` la nouvelle version amont. Sans paquet installé, c’est une
  /// installation.
  @discardableResult
  func update(_ package: PlaybookPackage, from root: URL, approvedCodeSkills: Set<String>,
              origin: PackageOrigin? = nil, now: Date = Date()) throws(PackageInstallError) -> URL {
    guard let plan = updatePlan(for: package, from: root) else {
      return try install(package, from: root, approvedCodeSkills: approvedCodeSkills, origin: origin, now: now)
    }
    switch plan.outcome {
    case .refused(let refusal): throw .updateRefused(refusal)
    case .upToDate: throw .upToDate(title: plan.title)
    case .update: break
    }
    let manager = FileManager.default
    let folder = plan.folder
    let token = UUID().uuidString
    let staging = directory.appendingPathComponent(".\(package.playbook.id).mise-a-jour-\(token)", isDirectory: true)
    let previous = directory.appendingPathComponent(".\(package.playbook.id).ancienne-\(token)", isDirectory: true)
    defer { try? manager.removeItem(at: staging) }
    do {
      guard plan.unreadable.isEmpty, let old = PackageInstallRecord.read(from: folder) else {
        throw PackageInstallError.copyFailed
      }
      try manager.copyItem(at: folder, to: staging)
      let proposed = staging.appendingPathComponent(PackageLock.proposedFolder, isDirectory: true)
      let originCopy = staging.appendingPathComponent(PackageLock.originFolder, isDirectory: true)
      let nextOrigin = staging.appendingPathComponent(PackageLock.originFolder + ".suivante", isDirectory: true)
      // Les propositions d’une mise à jour précédente sont des copies d’amont : la nouvelle les remplace.
      try? manager.removeItem(at: proposed)

      var files: [String: String] = [:]
      for file in plan.files where file.action != .removedUpstream {
        guard let theirs = file.theirs else { continue }
        if file.needsApproval && !approvedCodeSkills.contains(file.skill ?? "") {
          // Le code refusé reste tel qu’il était, avec son ancienne empreinte.
          guard let base = file.base else { continue }
          files[file.path] = base
          if manager.fileExists(atPath: originCopy.appendingPathComponent(file.path).path) {
            try Self.copy(file.path, from: originCopy, to: nextOrigin)
          }
          continue
        }
        switch file.action {
        case .replace, .add: try Self.copy(file.path, from: root, to: staging)
        case .compare: try Self.copy(file.path, from: root, to: proposed)
        case .unchanged, .keepYours, .removedUpstream: break
        }
        try Self.copy(file.path, from: root, to: nextOrigin)
        files[file.path] = theirs
      }

      try? manager.removeItem(at: originCopy)
      if manager.fileExists(atPath: nextOrigin.path) { try manager.moveItem(at: nextOrigin, to: originCopy) }
      let record = PackageInstallRecord(
        version: package.playbook.version, origin: origin ?? old.origin, installedAt: now,
        codeLeftOut: Self.codeLeftOut(plan, old: old, package: package, kept: files, approved: approvedCodeSkills),
        files: files, authors: package.playbook.authors)
      try record.data().write(to: staging.appendingPathComponent(PackageInstallRecord.fileName), options: .atomic)

      try manager.moveItem(at: folder, to: previous)
      do {
        try manager.moveItem(at: staging, to: folder)
      } catch {
        try? manager.moveItem(at: previous, to: folder)
        throw error
      }
      try? manager.removeItem(at: previous)
    } catch let error as PackageInstallError {
      throw error
    } catch {
      throw .copyFailed
    }
    return folder
  }

  /// Les skills sans leur code après la mise à jour : celles qui l’étaient déjà, et celles dont le code n’a pas été
  /// accepté et qui n’en ont aucun d’installé.
  private static func codeLeftOut(_ plan: PackageUpdatePlan, old: PackageInstallRecord, package: PlaybookPackage,
                                  kept: [String: String], approved: Set<String>) -> [String] {
    var leftOut = Set(old.codeLeftOut).intersection(package.skills.map(\.slug))
    for skill in plan.codeSkills where !approved.contains(skill) {
      let hasCode = plan.files.contains { $0.skill == skill && $0.isCode && kept[$0.path] != nil }
      if !hasCode { leftOut.insert(skill) }
    }
    return leftOut.sorted()
  }
}
