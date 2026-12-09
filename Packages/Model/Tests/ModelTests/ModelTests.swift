import Testing
@testable import Model

@Suite struct ModelModuleTests {
    @Test func moduleBuildsAndLinks() {
        #expect(ModelModule.name == "Model")
    }
}
