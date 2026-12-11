import AppKit
import IlotCore
import SwiftUI

/// Le logo d’un outil : l’image trouvée dans `logos/`, sinon ses initiales sur une tuile neutre. Une icône pleine
/// remplit la tuile ; un symbole aux coins transparents (Playwright, un SVG) y est posé avec une marge.
struct PosterLogo: View {
  let name: String
  let image: NSImage?
  var size: CGFloat = 52

  private var radius: CGFloat { size * 0.27 }

  var body: some View {
    let fills = image.map(PosterImages.fills) ?? false
    ZStack {
      RoundedRectangle(cornerRadius: radius, style: .continuous).fill(Tone.panel)
      if let image {
        Image(nsImage: image)
          .resizable()
          .interpolation(.high)
          .aspectRatio(contentMode: fills ? .fill : .fit)
          .padding(fills ? 0 : size * 0.16)
      } else {
        Text(LogoShelf.initials(name))
          .font(.system(size: size * 0.3, weight: .semibold, design: .rounded))
          .foregroundStyle(Tone.secondary)
      }
    }
    .frame(width: size, height: size)
    .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(Tone.separator, lineWidth: 0.5))
    .accessibilityHidden(true)
  }
}

/// La pastille d’une fiche du catalogue : son logo s’il est dans la base, sinon le symbole de son type.
struct CatalogBadge: View {
  let entry: CatalogEntry
  let logos: [String: NSImage]
  var size: CGFloat = 32

  var body: some View {
    if let image = logos[entry.id] {
      PosterLogo(name: entry.name, image: image, size: size)
    } else {
      GuideSymbol(symbol: CatalogSymbol.kind(entry.kind), size: size)
    }
  }
}

/// Une balise : ce que toi seul fais pendant l’étape. La seule couleur de l’affiche, celle de « à toi ».
struct PosterActTag: View {
  let act: HumanAct

  var body: some View {
    HStack(spacing: 5) {
      Image(systemName: Self.symbol(act.kind))
        .font(.system(size: 8, weight: .bold))
        .foregroundStyle(Color(nsColor: .windowBackgroundColor))
        .frame(width: 15, height: 15)
        .background(Circle().fill(Signal.waiting))
      Text(PosterText.act(act))
        .font(Typo.axis.weight(.semibold))
        .lineLimit(1)
    }
    .foregroundStyle(Signal.waiting)
    .padding(.leading, 3)
    .padding(.trailing, 8)
    .frame(height: 21)
    .background(Capsule().fill(Signal.waiting.opacity(0.12)))
    .overlay(Capsule().strokeBorder(Signal.waiting.opacity(0.22), lineWidth: 0.5))
    .accessibilityElement(children: .combine)
  }

  static func symbol(_ kind: HumanAct.Kind) -> String {
    switch kind {
    case .decide: "checkmark"
    case .steer: "location.north.fill"
    case .pay: "eurosign"
    case .account: "person.badge.plus"
    case .signIn: "key.fill"
    }
  }
}

/// Les logos, lus sur le disque hors de l’acteur principal, puis gardés par identifiant.
enum PosterImages {
  static func load(_ files: [String: URL]) async -> [String: NSImage] {
    let data = await Task.detached {
      files.compactMapValues { try? Data(contentsOf: $0, options: .mappedIfSafe) }
    }.value
    return data.compactMapValues { NSImage(data: $0) }
  }

  /// Les logos du catalogue : chaque fiche cherchée par son identifiant, puis par son nom.
  static func catalog(base: CompanyBase?, names: [(id: String, name: String)]) async -> [String: NSImage] {
    guard let base else { return [:] }
    let files = await Task.detached {
      let shelf = LogoShelf(base: base, playbookFolder: nil)
      var found: [String: URL] = [:]
      for (id, name) in names { found[id] = shelf.file(for: id) ?? shelf.file(for: name) }
      return found
    }.value
    return await load(files)
  }

  /// Une image pleine remplit sa tuile ; une image aux coins transparents, ou vectorielle, s’y pose avec une marge.
  static func fills(_ image: NSImage) -> Bool {
    guard let bitmap = image.representations.compactMap({ $0 as? NSBitmapImageRep }).first,
          bitmap.pixelsWide > 2, bitmap.pixelsHigh > 2 else { return false }
    let corners = [(1, 1), (bitmap.pixelsWide - 2, 1), (1, bitmap.pixelsHigh - 2), (bitmap.pixelsWide - 2, bitmap.pixelsHigh - 2)]
    return corners.allSatisfy { (bitmap.colorAt(x: $0.0, y: $0.1)?.alphaComponent ?? 1) > 0.9 }
  }
}
