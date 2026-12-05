// Dessine l’icône d’Îlot avec CoreGraphics, sans dépendance.
// Usage : swift Resources/Logo/make-icon.swift <clair|sombre> <dossier de sortie>
// Écrit un .iconset complet (16 à 512 px, @1x et @2x) et un aperçu 1024.
//
// L’idée : un îlot au milieu de l’eau, et autour, les cercles qu’il fait naître.
// Chaque cercle est l’anneau d’un projet, découpé en étapes comme dans l’Atelier :
// tes agents en font le tour pendant que tu restes au centre. Une seule étape est
// allumée en ambre : la décision qui t’attend.
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
  CGColor(
    srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
    blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

struct Palette {
  var top, bottom, done, current, track, island, rim: CGColor
}

let variant = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "sombre"
let outDir = URL(fileURLWithPath: CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : ".")
let palette: Palette =
  variant == "clair"
  ? Palette(
    top: rgb(0xF7F5F1), bottom: rgb(0xDCD8D0), done: rgb(0x9A968F), current: rgb(0x1C1C1E),
    track: rgb(0x000000, 0.09), island: rgb(0x000000), rim: rgb(0xFFFFFF, 0.6))
  : Palette(
    top: rgb(0x3A3A40), bottom: rgb(0x161618), done: rgb(0x6E6E75), current: rgb(0xF2F2F4),
    track: rgb(0xFFFFFF, 0.09), island: rgb(0x000000), rim: rgb(0xFFFFFF, 0.12))
let amber = rgb(0xFF9230)

// La grille macOS : un carré arrondi de 824 centré dans 1024.
let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
let center = CGPoint(x: 512, y: 512)

/// Un anneau : son rayon, et l’état de chacune de ses étapes.
enum Stage { case done, current, waiting, next }
struct Ring {
  var radius: CGFloat
  var stages: [Stage]
}

func draw(size: Int) -> CGImage {
  let space = CGColorSpace(name: CGColorSpace.sRGB)!
  let ctx = CGContext(
    data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: space,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  let s = CGFloat(size) / 1024
  ctx.translateBy(x: 0, y: CGFloat(size))
  ctx.scaleBy(x: s, y: -s)
  let small = size <= 32

  let tilePath = CGPath(roundedRect: tile, cornerWidth: 185, cornerHeight: 185, transform: nil)
  ctx.saveGState()
  if !small { ctx.setShadow(offset: CGSize(width: 0, height: 12 * s), blur: 28 * s, color: rgb(0, 0.3)) }
  ctx.addPath(tilePath)
  ctx.setFillColor(palette.bottom)
  ctx.fillPath()
  ctx.restoreGState()

  ctx.saveGState()
  ctx.addPath(tilePath)
  ctx.clip()
  let ground = CGGradient(colorsSpace: space, colors: [palette.top, palette.bottom] as CFArray, locations: [0, 1])!
  ctx.drawLinearGradient(ground, start: CGPoint(x: 512, y: tile.minY), end: CGPoint(x: 512, y: tile.maxY), options: [])

  // Trois projets, chacun à son étape. En petit, deux anneaux suffisent à le dire.
  let rings: [Ring] =
    small
    ? [
      Ring(radius: 300, stages: [.done, .waiting, .done, .done, .done, .done]),
      Ring(radius: 180, stages: [.done]),
    ]
    : [
      Ring(radius: 326, stages: [.done, .waiting, .done, .done, .done, .done]),
      Ring(radius: 248, stages: [.done, .done, .done, .done, .done, .done]),
      Ring(radius: 170, stages: [.done, .done, .done, .done, .done, .done]),
    ]
  let width: CGFloat = small ? 64 : 38
  for (depth, ring) in rings.enumerated() {
    // Comme des ronds dans l’eau : plus pâles à mesure qu’ils s’éloignent de l’îlot.
    let fade: CGFloat = small ? 1 : [0.5, 0.75, 1][depth]
    let span = 2 * CGFloat.pi / CGFloat(ring.stages.count)
    // L’écart entre deux étapes a la même longueur sur chaque anneau.
    let gap = ring.stages.count == 1 ? 0 : (width + (small ? 30 : 24)) / ring.radius
    for (i, stage) in ring.stages.enumerated() {
      let start = -CGFloat.pi / 2 + span * CGFloat(i) + gap / 2
      let end = start + span - gap
      let arc = CGMutablePath()
      arc.addArc(center: center, radius: ring.radius, startAngle: start, endAngle: end, clockwise: false)
      ctx.addPath(arc)
      ctx.setLineWidth(width)
      ctx.setLineCap(.round)
      switch stage {
      case .done: ctx.setStrokeColor(palette.done.copy(alpha: fade)!)
      case .current: ctx.setStrokeColor(palette.current)
      case .next: ctx.setStrokeColor(palette.track)
      case .waiting:
        if !small {
          ctx.saveGState()
          ctx.setShadow(offset: .zero, blur: 46 * s, color: rgb(0xFF9230, 0.75))
          ctx.setStrokeColor(amber)
          ctx.strokePath()
          ctx.restoreGState()
          ctx.addPath(arc)
        }
        ctx.setStrokeColor(amber)
      }
      ctx.strokePath()
    }
  }

  // L’îlot, au centre : toi.
  let r: CGFloat = small ? 80 : 82
  let island = CGRect(x: center.x - r, y: center.y - r, width: 2 * r, height: 2 * r)
  ctx.addEllipse(in: island)
  ctx.setFillColor(palette.island)
  ctx.fillPath()
  if !small {
    ctx.addEllipse(in: island.insetBy(dx: 1.5, dy: 1.5))
    ctx.setStrokeColor(palette.rim)
    ctx.setLineWidth(3)
    ctx.strokePath()
    ctx.addPath(tilePath)
    ctx.setStrokeColor(rgb(0xFFFFFF, variant == "clair" ? 0.55 : 0.10))
    ctx.setLineWidth(3)
    ctx.strokePath()
  }
  ctx.restoreGState()
  return ctx.makeImage()!
}

func write(_ image: CGImage, to url: URL) {
  let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
  CGImageDestinationAddImage(dest, image, nil)
  CGImageDestinationFinalize(dest)
}

let iconset = outDir.appendingPathComponent("AppIcon-\(variant).iconset")
try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
  write(draw(size: base), to: iconset.appendingPathComponent("icon_\(base)x\(base).png"))
  write(draw(size: base * 2), to: iconset.appendingPathComponent("icon_\(base)x\(base)@2x.png"))
}
write(draw(size: 1024), to: outDir.appendingPathComponent("ilot-\(variant).png"))
print("ok \(variant)")
