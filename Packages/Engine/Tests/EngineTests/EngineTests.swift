import Testing
@testable import Engine

@Suite struct EngineModuleTests {
    @Test func moduleBuildsAndLinks() {
        #expect(EngineModule.name == "Engine")
    }
}
