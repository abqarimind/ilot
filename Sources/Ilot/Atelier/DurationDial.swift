import AppKit
import IlotCore
import SwiftUI

/// Molette de durée, comme le minuteur de l’iPhone : une règle graduée qui défile sous un repère fixe au centre.
/// On la fait glisser à la souris (cliquer-glisser), à deux doigts sur le trackpad ou à la molette ; chaque cran
/// franchi donne un léger retour haptique, et la règle se cale sur le cran le plus proche au relâcher.
/// Les crans à gauche du repère prennent la couleur d’accent.
struct DurationDial: View {
  let values: [Int]
  @Binding var minutes: Int
  var tint: Color
  /// Couleur des crans au-delà du repère : blanc dans l’îlot (toujours noir), le texte du système dans l’Atelier.
  var rest: Color = .white
  /// Écart entre deux crans.
  var spacing: CGFloat = 16
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  /// Position continue (en crans) pendant un geste ; `nil` au repos : la règle suit `minutes`.
  @State private var position: CGFloat?
  @State private var anchor: CGFloat = 0

  private var index: Int {
    values.firstIndex(of: DurationScale.nearest(minutes, in: values)) ?? 0
  }

  var body: some View {
    let current = position ?? CGFloat(index)
    Canvas { context, size in
      draw(in: &context, size: size, at: current)
    }
    .frame(height: 52)
    .mask {
      LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.14),
                             .init(color: .black, location: 0.86), .init(color: .clear, location: 1)],
                     startPoint: .leading, endPoint: .trailing)
    }
    .overlay {
      DialInput(began: began, changed: changed, ended: ended)
    }
    .accessibilityElement()
    .accessibilityLabel("Durée")
    .accessibilityValue(IslandText.duration(seconds: TimeInterval(minutes * 60)))
    .accessibilityAdjustableAction { direction in
      step(direction == .increment ? 1 : -1)
    }
  }

  private func draw(in context: inout GraphicsContext, size: CGSize, at current: CGFloat) {
    let center = size.width / 2
    let baseline: CGFloat = 40
    for i in values.indices {
      let x = center + (CGFloat(i) - current) * spacing
      guard x > -spacing, x < size.width + spacing else { continue }
      let lit = x <= center + 0.5
      let labelled = DurationScale.labelled.contains(values[i])
      let height: CGFloat = labelled ? 20 : 13
      var tick = Path()
      tick.move(to: CGPoint(x: x, y: baseline - height))
      tick.addLine(to: CGPoint(x: x, y: baseline))
      context.stroke(tick, with: .color(lit ? tint : rest.opacity(0.32)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
      // Demi-cran entre deux valeurs : la règle reste dense, comme celle du minuteur.
      if i < values.count - 1 {
        let half = x + spacing / 2
        var minor = Path()
        minor.move(to: CGPoint(x: half, y: baseline - 7))
        minor.addLine(to: CGPoint(x: half, y: baseline))
        context.stroke(minor, with: .color(half <= center ? tint.opacity(0.55) : rest.opacity(0.18)),
                       style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
      }
      if labelled {
        let text = Text(DurationScale.label(values[i]))
          .font(.system(size: 10, weight: .semibold).monospacedDigit())
          .foregroundStyle(lit ? tint : rest.opacity(0.55))
        context.draw(text, at: CGPoint(x: x, y: 7), anchor: .center)
      }
    }
    // Le repère : un petit triangle sous la règle, au centre.
    var marker = Path()
    marker.move(to: CGPoint(x: center - 5, y: baseline + 11))
    marker.addLine(to: CGPoint(x: center + 5, y: baseline + 11))
    marker.addLine(to: CGPoint(x: center, y: baseline + 4))
    marker.closeSubpath()
    context.fill(marker, with: .color(tint))
  }

  // MARK: Geste

  private func began() {
    anchor = position ?? CGFloat(index)
    position = anchor
  }

  /// `dx` : déplacement depuis le début du geste. Glisser vers la droite amène les durées plus courtes au repère.
  private func changed(_ dx: CGFloat) {
    let next = min(max(anchor - dx / spacing, 0), CGFloat(values.count - 1))
    position = next
    let rounded = Int(next.rounded())
    if values[rounded] != minutes {
      minutes = values[rounded]
      NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
    }
  }

  private func ended() {
    withAnimation(reduceMotion ? .easeOut(duration: 0.12) : .spring(response: 0.3, dampingFraction: 0.82)) {
      position = nil
    }
  }

  private func step(_ delta: Int) {
    let next = min(max(index + delta, 0), values.count - 1)
    withAnimation(reduceMotion ? .easeOut(duration: 0.12) : .spring(response: 0.3, dampingFraction: 0.82)) {
      minutes = values[next]
    }
  }
}

/// La grande durée, à côté de la molette : « 15 min », « 1 h 30 » ; les chiffres défilent comme un compteur.
struct DurationReadout: View {
  let minutes: Int
  var size: CGFloat = 30
  var color: Color
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    Text(IslandText.duration(seconds: TimeInterval(minutes * 60)))
      .font(.system(size: size, weight: .semibold, design: .rounded))
      .monospacedDigit()
      .foregroundStyle(color)
      .contentTransition(.numericText(value: Double(minutes)))
      .animation(reduceMotion ? nil : .snappy(duration: 0.22), value: minutes)
      .lineLimit(1)
  }
}

/// Reçoit le cliquer-glisser, le défilement à deux doigts et la molette de la souris au-dessus de la règle.
/// Une vue AppKit : SwiftUI ne donne pas le défilement horizontal du trackpad sur macOS.
private struct DialInput: NSViewRepresentable {
  let began: () -> Void
  let changed: (CGFloat) -> Void
  let ended: () -> Void

  func makeNSView(context: Context) -> InputView {
    let view = InputView()
    view.handlers = (began, changed, ended)
    return view
  }

  func updateNSView(_ view: InputView, context: Context) {
    view.handlers = (began, changed, ended)
  }

  final class InputView: NSView {
    var handlers: (began: () -> Void, changed: (CGFloat) -> Void, ended: () -> Void)?
    private var start: CGFloat = 0
    private var scrolled: CGFloat = 0
    private var scrolling = false
    private var settle: DispatchWorkItem?

    // L’îlot est dans un panneau qui ne devient jamais actif : le premier clic doit compter.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
      start = event.locationInWindow.x
      handlers?.began()
    }

    override func mouseDragged(with event: NSEvent) {
      handlers?.changed(event.locationInWindow.x - start)
    }

    override func mouseUp(with event: NSEvent) {
      handlers?.ended()
    }

    override func scrollWheel(with event: NSEvent) {
      // Deux doigts : horizontal surtout ; molette de souris : un pas vertical vaut un cran.
      let delta = abs(event.scrollingDeltaX) >= abs(event.scrollingDeltaY)
        ? event.scrollingDeltaX
        : -event.scrollingDeltaY * (event.hasPreciseScrollingDeltas ? 1 : 16)
      if !scrolling {
        scrolling = true
        scrolled = 0
        handlers?.began()
      }
      scrolled += delta
      handlers?.changed(scrolled)
      // Fin du geste (doigts levés, élan terminé, ou une pause de la molette) : la règle se cale.
      settle?.cancel()
      let finish = DispatchWorkItem { [weak self] in
        guard let self, self.scrolling else { return }
        self.scrolling = false
        self.handlers?.ended()
      }
      settle = finish
      let over = event.momentumPhase.contains(.ended) || (event.phase.contains(.ended) && event.momentumPhase.isEmpty)
      DispatchQueue.main.asyncAfter(deadline: .now() + (over ? 0.05 : 0.18), execute: finish)
    }
  }
}
