import Foundation

public struct SpoolReader {
  public let url: URL
  private var offset: UInt64 = 0
  private var carry = Data()
  private var tailWindow: UInt64?

  /// `tailWindow` : à la première lecture, ne lire que les derniers octets du fichier (le début de la ligne coupée est ignoré).
  /// Évite de rejouer des semaines d'historique au lancement.
  public init(url: URL, tailWindow: UInt64? = nil) {
    self.url = url
    self.tailWindow = tailWindow
  }

  /// Lit ce qui a été ajouté depuis le dernier appel et renvoie les évènements complets.
  public mutating func readNew() -> [HookEvent] {
    guard let handle = try? FileHandle(forReadingFrom: url) else { return [] }
    defer { try? handle.close() }
    let size = (try? handle.seekToEnd()) ?? 0
    if size < offset {
      offset = 0
      carry.removeAll()
    }
    var skipPartialLine = false
    if let window = tailWindow {
      tailWindow = nil
      if size > window {
        offset = size - window
        skipPartialLine = true
      }
    }
    try? handle.seek(toOffset: offset)
    var chunk = (try? handle.readToEnd()) ?? Data()
    offset += UInt64(chunk.count)
    if skipPartialLine, let newline = chunk.firstIndex(of: 0x0A) {
      chunk = Data(chunk[chunk.index(after: newline)...])
    }
    carry.append(chunk)

    var events: [HookEvent] = []
    // Recherche des fins de ligne avec memchr, puis retrait du préfixe consommé en une fois : lecture linéaire.
    let consumed = carry.withUnsafeBytes { (buffer: UnsafeRawBufferPointer) -> Int in
      guard let base = buffer.baseAddress else { return 0 }
      var start = 0
      while start < buffer.count, let hit = memchr(base + start, 0x0A, buffer.count - start) {
        let end = base.distance(to: UnsafeRawPointer(hit))
        let bytes = UnsafeRawBufferPointer(rebasing: buffer[start..<end])
        if let event = HookEvent.parse(line: String(decoding: bytes, as: UTF8.self)) {
          events.append(event)
        }
        start = end + 1
      }
      return start
    }
    carry = Data(carry.dropFirst(consumed))
    return events
  }
}
