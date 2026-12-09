import AppKit
import IlotCore
import SwiftUI

/// Le logo d’un outil : l’image trouvée dans `logos/`, sinon ses initiales sur une tuile neutre. Une icône carrée
/// (JPEG) remplit la tuile ; un symbole sur fond transparent (SVG, PNG) y est posé avec une marge.
struct PosterLogo: View {
  let name: String
  let image: NSImage?
  let fills: Bool
  var size: CGFloat = 52

  private var radius: CGFloat { size * 0.27 }

  var body: some View {
    ZStack {
      RoundedRectangle(cornerRadius: radius, style: .continuous).fill(Tone.panel)
      if let image {
        Image(nsImage: image)
          .resizable()
          .interpolation(.high)
          .aspectRatio(contentMode: fills ? .fill : .fit)
          .padding(fills ? 0 : size * 0.2)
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

/// Les logos d’une affiche, lus sur le disque hors de l’acteur principal, puis gardés par slug.
enum PosterImages {
  static func load(_ files: [String: URL]) async -> [String: NSImage] {
    let data = await Task.detached {
      files.compactMapValues { try? Data(contentsOf: $0, options: .mappedIfSafe) }
    }.value
    return data.compactMapValues { NSImage(data: $0) }
  }

  /// Une icône carrée et pleine remplit sa tuile ; un symbole détouré s’y pose avec une marge.
  static func fills(_ url: URL?) -> Bool {
    guard let ext = url?.pathExtension.lowercased() else { return true }
    return ext == "jpg" || ext == "jpeg"
  }
}
