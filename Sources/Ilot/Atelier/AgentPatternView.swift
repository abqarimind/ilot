import IlotCore
import SwiftUI

/// Le geste des agents d’une étape, dessiné et animé : des points (les agents), un anneau qui tourne autour de celui qui
/// réfléchit, un grain qui suit le chemin du travail. Ce qui se voit à chaque instant vient de `AgentPatternFigure` ;
/// la vue ne fait que le dessiner.
struct AgentPatternView: View {
  /// Ce que montre le dessin.
  enum Mode: Equatable {
    /// L’image de fin : tous les agents ont travaillé. C’est aussi l’image de « Réduire les animations ».
    case resting
    /// L’image de départ, avant que l’explication n’atteigne l’étape.
    case waiting
    /// Le déroulé, depuis `start`, à la vitesse donnée ; en boucle ou une seule fois.
    case playing(start: Date, speed: Double, loops: Bool)
  }

  let pattern: AgentPattern
  var mode: Mode = .resting
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private var figure: AgentPatternFigure { .figure(for: pattern) }

  var body: some View {
    TimelineView(.animation(paused: !isPlaying)) { context in
      Canvas { canvas, size in
        draw(in: &canvas, size: size, time: time(at: context.date))
      }
    }
    .accessibilityHidden(true)
  }

  private var isPlaying: Bool {
    if case .playing = mode, !reduceMotion { true } else { false }
  }

  /// L’instant du déroulé à dessiner, en millisecondes. En boucle, un temps de pause sur l’image de fin.
  private func time(at date: Date) -> Double {
    switch mode {
    case .resting: return figure.duration
    case .waiting: return 0
    case .playing(let start, let speed, let loops):
      if reduceMotion { return figure.duration }
      let elapsed = max(0, date.timeIntervalSince(start)) * 1000 * speed
      guard loops else { return min(elapsed, figure.duration) }
      let cycle = figure.duration + 420
      return min(elapsed.truncatingRemainder(dividingBy: cycle), figure.duration)
    }
  }

  private func draw(in canvas: inout GraphicsContext, size: CGSize, time: Double) {
    let scale = min(size.width, size.height) / 48
    canvas.translateBy(x: (size.width - 48 * scale) / 2, y: (size.height - 48 * scale) / 2)
    canvas.scaleBy(x: scale, y: scale)
    let frame = figure.frame(at: time)
    let ink = GraphicsContext.Shading.color(.primary)
    let line = StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round)

    // Les chemins : pâles, plus nets une fois parcourus ; la voie non suivie d’un aiguillage en pointillé.
    for track in figure.tracks where !track.isHidden {
      let path = Self.path(track.segments)
      let opacity = frame.travelled.contains(track.id) ? 0.62 : 0.22
      let style = track.isAlternative ? StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [2, 2.5]) : line
      canvas.stroke(path, with: .color(.primary.opacity(track.isAlternative ? 0.22 : opacity)), style: style)
    }
    if let diamond = figure.diamond { drawDiamond(diamond, frame: frame, time: time, in: &canvas, ink: ink) }

    // Les agents : un rond vide, plein quand il a travaillé ; l’orchestrateur porte un anneau.
    for node in figure.nodes {
      let center = CGPoint(x: node.x, y: node.y)
      if node.isLead { canvas.stroke(Self.circle(center, 4.6), with: .color(.primary.opacity(0.22)), style: line) }
      let dot = Self.circle(center, node.isLead ? 2.8 : 3.1)
      if frame.lit.contains(node.id) { canvas.fill(dot, with: ink) }
      canvas.stroke(dot, with: ink, style: StrokeStyle(lineWidth: 1.4))
      // Il réfléchit : un arc qui tourne autour de lui.
      if frame.thinking.contains(node.id) {
        let radius = node.isLead ? 7.5 : 6.4
        let turn = (time / 760).truncatingRemainder(dividingBy: 1) * 360
        var arc = Path()
        arc.addArc(center: center, radius: radius, startAngle: .degrees(turn), endAngle: .degrees(turn + 80),
                   clockwise: false)
        canvas.stroke(arc, with: ink, style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
      }
    }

    // Le travail qui passe : un grain lumineux sur le chemin.
    for packet in frame.packets {
      guard let track = figure.tracks.first(where: { $0.id == packet.track }) else { continue }
      let point = Self.path(track.segments).trimmedPath(from: 0, to: packet.progress).currentPoint ?? .zero
      canvas.fill(Self.circle(point, 3.8), with: .color(.primary.opacity(0.18)))
      canvas.fill(Self.circle(point, 1.9), with: ink)
    }
  }

  /// Le losange de l’aiguillage : il tourne en choisissant, puis reste plein.
  private func drawDiamond(_ at: (x: Double, y: Double), frame: AgentPatternFigure.Frame, time: Double,
                           in canvas: inout GraphicsContext, ink: GraphicsContext.Shading) {
    var angle = 0.0
    var grow = 1.0
    for case .decide(let start, let duration) in figure.events where time >= start && time < start + duration {
      let progress = (time - start) / duration
      angle = progress * 180
      grow = 1 + 0.35 * sin(progress * .pi)
    }
    var shape = Path()
    shape.move(to: CGPoint(x: 0, y: -5))
    shape.addLine(to: CGPoint(x: 5, y: 0))
    shape.addLine(to: CGPoint(x: 0, y: 5))
    shape.addLine(to: CGPoint(x: -5, y: 0))
    shape.closeSubpath()
    let placed = shape.applying(CGAffineTransform(rotationAngle: angle * .pi / 180).scaledBy(x: grow, y: grow)
      .concatenating(CGAffineTransform(translationX: at.x, y: at.y)))
    if frame.decided { canvas.fill(placed, with: ink) }
    canvas.stroke(placed, with: ink, style: StrokeStyle(lineWidth: 1.4, lineJoin: .round))
  }

  private static func circle(_ center: CGPoint, _ radius: Double) -> Path {
    Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
  }

  static func path(_ segments: [AgentPatternFigure.Segment]) -> Path {
    var path = Path()
    for segment in segments {
      switch segment {
      case .move(let x, let y): path.move(to: CGPoint(x: x, y: y))
      case .line(let x, let y): path.addLine(to: CGPoint(x: x, y: y))
      case .curve(let x1, let y1, let x2, let y2, let x, let y):
        path.addCurve(to: CGPoint(x: x, y: y), control1: CGPoint(x: x1, y: y1), control2: CGPoint(x: x2, y: y2))
      }
    }
    return path
  }
}
