import Foundation

public struct TranscriptDigest: Equatable, Sendable {
  public var firstPrompt: String?
  public var recentPrompts: [String]
  public var lastAssistantText: String?

  public init(firstPrompt: String? = nil, recentPrompts: [String] = [], lastAssistantText: String? = nil) {
    self.firstPrompt = firstPrompt
    self.recentPrompts = recentPrompts
    self.lastAssistantText = lastAssistantText
  }
}

public enum Transcript {
  public static func digest(jsonl: String, maxPrompts: Int = 5) -> TranscriptDigest {
    var prompts: [String] = []
    var lastAssistant: String?
    for line in jsonl.split(separator: "\n") {
      guard let object = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
            object["isSidechain"] as? Bool != true,
            object["isMeta"] as? Bool != true,
            object["isCompactSummary"] as? Bool != true,
            let type = object["type"] as? String, type == "user" || type == "assistant",
            let message = object["message"] as? [String: Any]
      else { continue }
      let text = texts(in: message["content"])
        .filter { !$0.hasPrefix("<") }
        .joined(separator: "\n")
        .trimmingCharacters(in: .whitespacesAndNewlines)
      guard !text.isEmpty, !(type == "user" && text.hasPrefix("[Request interrupted")) else { continue }
      if type == "user" { prompts.append(text) } else { lastAssistant = text }
    }
    return TranscriptDigest(firstPrompt: prompts.first, recentPrompts: Array(prompts.suffix(maxPrompts)), lastAssistantText: lastAssistant)
  }

  /// Résume un fichier de transcription sans le lire en entier : début (première demande) et fin (demandes récentes, dernière réponse).
  public static func digest(fileAt url: URL, headBytes: Int = 262_144, tailBytes: Int = 2_097_152) -> TranscriptDigest {
    guard let handle = try? FileHandle(forReadingFrom: url) else { return TranscriptDigest() }
    defer { try? handle.close() }
    guard let size = try? handle.seekToEnd() else { return TranscriptDigest() }
    if size <= UInt64(headBytes + tailBytes) {
      try? handle.seek(toOffset: 0)
      let data = (try? handle.readToEnd()) ?? Data()
      return digest(jsonl: String(decoding: data, as: UTF8.self))
    }
    try? handle.seek(toOffset: 0)
    var head = (try? handle.read(upToCount: headBytes)) ?? Data()
    // La dernière ligne du début est probablement coupée.
    if let last = head.lastIndex(of: 0x0A) { head = Data(head[head.startIndex...last]) }
    try? handle.seek(toOffset: size - UInt64(tailBytes))
    var tail = (try? handle.readToEnd()) ?? Data()
    // La première ligne de la fin est probablement coupée.
    if let first = tail.firstIndex(of: 0x0A) { tail = Data(tail[tail.index(after: first)...]) }
    let headDigest = digest(jsonl: String(decoding: head, as: UTF8.self))
    let tailDigest = digest(jsonl: String(decoding: tail, as: UTF8.self))
    return TranscriptDigest(
      firstPrompt: headDigest.firstPrompt,
      // Pas de repli sur le début : des demandes anciennes passeraient pour récentes. L'appelant a `session.lastPrompt`.
      recentPrompts: tailDigest.recentPrompts,
      lastAssistantText: tailDigest.lastAssistantText ?? headDigest.lastAssistantText)
  }

  static func texts(in content: Any?) -> [String] {
    if let string = content as? String { return [string] }
    guard let blocks = content as? [[String: Any]] else { return [] }
    return blocks.compactMap { block in
      block["type"] as? String == "text" ? block["text"] as? String : nil
    }
  }
}
