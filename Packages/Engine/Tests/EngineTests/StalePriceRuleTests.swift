import Foundation
import Model
import Testing
@testable import Engine

private struct FixedTime: TimeProvider {
    let now: ContinuousClock.Instant
}

private func isStale(afterAge age: Duration) -> Bool {
    let received = ContinuousClock.now
    let rule = StalePriceRule(time: FixedTime(now: received.advanced(by: age)))
    return rule.isStale(PriceSnapshot(price: 100, receivedAt: received))
}

struct StalePriceRuleTests {
    @Test(arguments: [Duration.zero, .seconds(1), .seconds(5)])
    func aPriceNoOlderThanFiveSecondsIsFresh(age: Duration) {
        #expect(!isStale(afterAge: age))
    }

    @Test(arguments: [Duration.milliseconds(5001), .seconds(60), .seconds(86_400)])
    func aPriceOlderThanFiveSecondsIsStale(age: Duration) {
        #expect(isStale(afterAge: age))
    }

    @Test func theAgeLimitCanBeChanged() {
        let received = ContinuousClock.now
        let rule = StalePriceRule(time: FixedTime(now: received.advanced(by: .seconds(8))), maximumAge: .seconds(10))

        #expect(!rule.isStale(PriceSnapshot(price: 100, receivedAt: received)))
    }
}
