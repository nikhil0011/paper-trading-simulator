import Testing

@testable import Persistence

@Suite struct PersistenceModuleTests {
    @Test func moduleBuildsAndLinks() {
        #expect(PersistenceModule.name == "Persistence")
    }
}
