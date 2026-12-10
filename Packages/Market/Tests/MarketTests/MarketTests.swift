import Testing

@testable import Market

@Suite struct MarketModuleTests {
    @Test func moduleBuildsAndLinks() {
        #expect(MarketModule.name == "Market")
    }
}
