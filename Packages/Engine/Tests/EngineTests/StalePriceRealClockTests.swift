import Model
import Testing

@testable import Engine

struct StalePriceRealClockTests {
    @Test func aPriceJustReceivedIsFresh() {
        let rule = StalePriceRule(time: ContinuousTimeProvider())

        #expect(!rule.isStale(PriceSnapshot(price: 100, receivedAt: .now)))
    }

    // Really waits: a provider that returned a frozen instant would pass every
    // other test.
    @Test func aPriceBecomesStaleAsRealTimePasses() async throws {
        let rule = StalePriceRule(
            time: ContinuousTimeProvider(),
            maximumAge: .milliseconds(50)
        )
        let snapshot = PriceSnapshot(price: 100, receivedAt: .now)

        try await Task.sleep(for: .milliseconds(100))

        #expect(rule.isStale(snapshot))
    }
}
