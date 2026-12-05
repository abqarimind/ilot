import Foundation

/// Union d’intervalles de temps, en secondes depuis 1970 : triés, disjoints, non vides.
struct IntervalSet: Equatable, Sendable {
  struct Span: Equatable, Sendable {
    var start: Double
    var end: Double
  }

  private(set) var spans: [Span]

  init(_ pairs: [(Double, Double)] = []) {
    self.init(spans: pairs.map { Span(start: $0.0, end: $0.1) })
  }

  init(spans raw: [Span]) {
    var merged: [Span] = []
    for span in raw.filter({ $0.end > $0.start }).sorted(by: { $0.start < $1.start }) {
      if let last = merged.last, span.start <= last.end {
        merged[merged.count - 1].end = max(last.end, span.end)
      } else {
        merged.append(span)
      }
    }
    spans = merged
  }

  var total: TimeInterval { spans.reduce(0) { $0 + ($1.end - $1.start) } }

  func union(_ other: IntervalSet) -> IntervalSet {
    IntervalSet(spans: spans + other.spans)
  }

  func intersection(_ other: IntervalSet) -> IntervalSet {
    var result: [Span] = []
    var i = 0
    var j = 0
    while i < spans.count, j < other.spans.count {
      let a = spans[i]
      let b = other.spans[j]
      let start = max(a.start, b.start)
      let end = min(a.end, b.end)
      if end > start { result.append(Span(start: start, end: end)) }
      if a.end < b.end { i += 1 } else { j += 1 }
    }
    return IntervalSet(spans: result)
  }

  /// Ce qui reste une fois `other` retiré.
  func subtracting(_ other: IntervalSet) -> IntervalSet {
    var result: [Span] = []
    var j = 0
    for span in spans {
      var start = span.start
      while j < other.spans.count, other.spans[j].end <= start { j += 1 }
      var k = j
      while k < other.spans.count, other.spans[k].start < span.end {
        let hole = other.spans[k]
        if hole.start > start { result.append(Span(start: start, end: hole.start)) }
        start = max(start, hole.end)
        k += 1
      }
      if span.end > start { result.append(Span(start: start, end: span.end)) }
    }
    return IntervalSet(spans: result)
  }

  func clipped(to bound: Span) -> IntervalSet {
    intersection(IntervalSet(spans: [bound]))
  }
}
