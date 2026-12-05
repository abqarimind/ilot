import CoreGraphics
import Testing
@testable import IlotCore

@Test func `notch is the gap between the two auxiliary areas`() {
  let notch = NotchLayout.notch(
    screenFrame: CGRect(x: 0, y: 0, width: 1512, height: 982),
    auxLeft: CGRect(x: 0, y: 950, width: 663, height: 32),
    auxRight: CGRect(x: 848, y: 950, width: 664, height: 32),
    safeTop: 32)
  #expect(notch == CGRect(x: 663, y: 950, width: 185, height: 32))
}

@Test func `a screen without a notch gets a centered stand-in`() {
  let notch = NotchLayout.notch(screenFrame: CGRect(x: 0, y: 0, width: 1920, height: 1080), auxLeft: nil, auxRight: nil, safeTop: 0)
  #expect(notch == CGRect(x: 867.5, y: 1056, width: 185, height: 24))
}

@Test func `panel is centered on the notch and hangs from the top edge`() {
  let frame = NotchLayout.panelFrame(notch: CGRect(x: 663, y: 950, width: 185, height: 32), canvas: CGSize(width: 520, height: 280))
  #expect(frame == CGRect(x: 495.5, y: 702, width: 520, height: 280))
}

@Test func `notch does not depend on the screen origin`() {
  let notch = NotchLayout.notch(
    screenFrame: CGRect(x: 2560, y: 0, width: 1512, height: 982),
    auxLeft: CGRect(x: 0, y: 950, width: 663, height: 32),
    auxRight: CGRect(x: 848, y: 950, width: 664, height: 32),
    safeTop: 32)
  #expect(notch == CGRect(x: 3223, y: 950, width: 185, height: 32))
}

@Test func `hit rects are the notch stem and the card below the menu bar`() {
  let panel = CGRect(x: 495.5, y: 722, width: 520, height: 280)
  let metrics = IslandMetrics(width: 400, height: 84, radius: 22, shoulder: 6, stemWidth: 185)
  let rects = NotchLayout.hitRects(panelFrame: panel, metrics: metrics, notchHeight: 32)
  // La tige descend jusqu’à la carte (à travers les épaules) : aucun trou entre l’encoche et la carte.
  #expect(rects == [CGRect(x: 663, y: 964, width: 185, height: 38), CGRect(x: 555.5, y: 918, width: 400, height: 46)])
  // Rien de plus large que l’encoche dans la bande de la barre des menus.
  let band = CGRect(x: panel.minX, y: panel.maxY - 32, width: panel.width, height: 32)
  for rect in rects { #expect(rect.intersection(band).width <= 185) }
}

@Test func `an island inside the notch is just its stem`() {
  let panel = CGRect(x: 495.5, y: 722, width: 520, height: 280)
  let idle = IslandMetrics(width: 179, height: 30, radius: 8, shoulder: 0, stemWidth: 179)
  #expect(NotchLayout.hitRects(panelFrame: panel, metrics: idle, notchHeight: 32) == [CGRect(x: 666, y: 972, width: 179, height: 30)])
}
