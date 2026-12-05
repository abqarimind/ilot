import Foundation
import Testing
@testable import IlotCore

private func folder() throws -> URL {
  let url = FileManager.default.temporaryDirectory.appendingPathComponent("ilot-desktop-\(UUID().uuidString)")
  try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
  return url
}

private func write(_ text: String, _ path: String, in root: URL, modified: Date? = nil) throws {
  let url = root.appendingPathComponent(path)
  try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
  try Data(text.utf8).write(to: url)
  if let modified { try FileManager.default.setAttributes([.modificationDate: modified], ofItemAtPath: url.path) }
}

@Test func `finds the desktop session of a CLI session two folders down`() throws {
  let root = try folder()
  defer { try? FileManager.default.removeItem(at: root) }
  try write(#"{"sessionId":"local_aaa","cliSessionId":"autre"}"#, "u1/o1/local_aaa.json", in: root)
  try write(#"{"sessionId":"local_088e0961-3b2c","cliSessionId":"917d1511"}"#, "u1/o2/local_088e0961-3b2c.json", in: root)
  try write("pas du json", "u2/o1/local_bad.json", in: root)
  try write(#"{"sessionId":"local_zzz","cliSessionId":"917d1511"}"#, "u2/local_trop_haut.json", in: root)
  #expect(DesktopSessions.desktopID(forCLISession: "917d1511", in: root) == "local_088e0961-3b2c")
  #expect(DesktopSessions.desktopID(forCLISession: "inconnue", in: root) == nil)
}

@Test func `ignores ids that are not desktop session ids`() throws {
  let root = try folder()
  defer { try? FileManager.default.removeItem(at: root) }
  try write(#"{"sessionId":"local_../../x","cliSessionId":"c1"}"#, "a/b/local_1.json", in: root)
  try write(#"{"sessionId":"remote_abc","cliSessionId":"c2"}"#, "a/b/local_2.json", in: root)
  try write(#"{"sessionId":"local_\#(String(repeating: "a", count: 65))","cliSessionId":"c3"}"#, "a/b/local_3.json", in: root)
  try write(#"{"sessionId":"local_ok&x=1","cliSessionId":"c4"}"#, "a/b/local_4.json", in: root)
  for cli in ["c1", "c2", "c3", "c4"] { #expect(DesktopSessions.desktopID(forCLISession: cli, in: root) == nil, "\(cli)") }
}

@Test func `the most recent desktop session wins and a missing folder is nil`() throws {
  let root = try folder()
  defer { try? FileManager.default.removeItem(at: root) }
  try write(#"{"sessionId":"local_old","cliSessionId":"c"}"#, "a/b/local_old.json", in: root, modified: Date(timeIntervalSince1970: 1_000))
  try write(#"{"sessionId":"local_new","cliSessionId":"c"}"#, "a/c/local_new.json", in: root, modified: Date(timeIntervalSince1970: 2_000))
  #expect(DesktopSessions.desktopID(forCLISession: "c", in: root) == "local_new")
  #expect(DesktopSessions.desktopID(forCLISession: "c", in: root.appendingPathComponent("absent")) == nil)
}

@Test func `the resume link targets the desktop session`() {
  #expect(DesktopSessions.resumeURL(desktopID: "local_088e0961-3b2c")?.absoluteString
          == "claude://code/continue?session=local_088e0961-3b2c&source=desktop_action")
  #expect(DesktopSessions.resumeURL(desktopID: "local_../x") == nil)
}
