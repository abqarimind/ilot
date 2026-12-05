import Testing
@testable import IlotCore

@Test func `the client is shown only when it adds something to the name`() {
  #expect(ProjectCard(root: "/u/a", name: "Site DELTA", client: "DELTA").distinctClient == "DELTA")
  #expect(ProjectCard(root: "/u/b", name: "Phare", client: "Phare").distinctClient == nil)
  #expect(ProjectCard(root: "/u/c", name: "la ruche", client: " La Ruche ").distinctClient == nil)
  #expect(ProjectCard(root: "/u/d", name: "Herbier", client: "Herbiér").distinctClient == nil)
  #expect(ProjectCard(root: "/u/e", name: "x", client: "").distinctClient == nil)
  #expect(ProjectCard(root: "/u/f", name: "x", client: nil).distinctClient == nil)
}
