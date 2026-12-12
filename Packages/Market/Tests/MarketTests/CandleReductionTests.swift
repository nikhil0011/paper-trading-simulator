import Foundation
import Model
import Testing

@testable import Market

private func candle(
    minute: Int,
    open: Decimal,
    high: Decimal,
    low: Decimal,
    close: Decimal,
    isForming: Bool = false
) -> Candle {
    Candle(
        openTime: Date(timeIntervalSince1970: TimeInterval(minute) * 60),
        open: open,
        high: high,
        low: low,
        close: close,
        volume: 2,
        isForming: isForming
    )
}

private let candles = [
    candle(minute: 0, open: 10, high: 12, low: 9, close: 11),
    candle(minute: 1, open: 11, high: 30, low: 10, close: 12),
    candle(minute: 2, open: 12, high: 13, low: 1, close: 8),
    candle(minute: 3, open: 8, high: 9, low: 7, close: 9, isForming: true),
]

struct CandleReductionTests {
    @Test func aMergedCandleKeepsTheFirstOpenTheExtremesAndTheLastClose() {
        let merged = CandleReduction.reduced(candles, by: 3, interval: .oneMinute)

        #expect(merged.count == 2)
        #expect(merged.first?.open == 10)
        #expect(merged.first?.high == 30)
        #expect(merged.first?.low == 1)
        #expect(merged.first?.close == 8)
        #expect(merged.first?.volume == 6)
        #expect(merged.first?.isForming == false)
        #expect(merged.last?.isForming == true)
    }

    @Test func groupsStayPutWhenTheOldestCandleLeaves() {
        let all = CandleReduction.reduced(candles, by: 2, interval: .oneMinute)
        let later = CandleReduction.reduced(
            Array(candles.dropFirst()),
            by: 2,
            interval: .oneMinute
        )

        #expect(all.map(\.openTime) == later.map(\.openTime))
    }

    @Test func aGroupOfOneChangesNothing() {
        #expect(CandleReduction.reduced(candles, by: 1, interval: .oneMinute) == candles)
    }
}
