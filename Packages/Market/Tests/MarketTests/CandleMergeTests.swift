import Foundation
import Model
import Testing

@testable import Market

private func candle(
    minute: Int,
    high: Decimal = 110,
    low: Decimal = 90,
    close: Decimal = 100,
    volume: Decimal = 1,
    forming: Bool = false
) -> Candle {
    Candle(
        openTime: Date(timeIntervalSince1970: TimeInterval(minute * 60)),
        open: 100,
        high: high,
        low: low,
        close: close,
        volume: volume,
        isForming: forming
    )
}

struct CandleMergeTests {
    @Test func candlesOnOnlyOneSideAreKeptInTimeOrder() {
        let merged = CandleMerge.merged(
            [candle(minute: 3), candle(minute: 1)],
            with: [candle(minute: 4), candle(minute: 2)]
        )

        #expect(merged == [1, 2, 3, 4].map { candle(minute: $0) })
    }

    @Test func theRESTCopyReplacesAFinishedCandle() {
        let rest = candle(minute: 1, high: 105, low: 95, close: 101, volume: 3)

        let merged = CandleMerge.merged([candle(minute: 1)], with: [rest])

        #expect(merged == [rest])
    }

    // Each side supplies one extreme in turn, so keeping only one side's range cannot pass.
    @Test(arguments: [
        (ourHigh: Decimal(120), ourLow: Decimal(95), restHigh: Decimal(115), restLow: Decimal(80)),
        (ourHigh: 115, ourLow: 80, restHigh: 120, restLow: 95),
    ])
    func aFormingCandleKeepsTheWidestRangeAndTakesTheRESTCloseAndVolume(
        ourHigh: Decimal,
        ourLow: Decimal,
        restHigh: Decimal,
        restLow: Decimal
    ) {
        let ours = candle(
            minute: 1,
            high: ourHigh,
            low: ourLow,
            close: 118,
            volume: 5,
            forming: true
        )
        let rest = candle(
            minute: 1,
            high: restHigh,
            low: restLow,
            close: 99,
            volume: 7,
            forming: true
        )

        let merged = CandleMerge.merged([ours], with: [rest])

        let expected = candle(minute: 1, high: 120, low: 80, close: 99, volume: 7, forming: true)
        #expect(merged == [expected])
    }

    @Test func aFormingCandleThatHasFinishedIsReplaced() {
        let ours = candle(minute: 1, high: 120, low: 80, forming: true)
        let rest = candle(minute: 1, high: 115, low: 85)

        #expect(CandleMerge.merged([ours], with: [rest]) == [rest])
    }

    @Test func aFinishedCandleIsNeverReopenedByAFormingCopy() {
        let ours = candle(minute: 1, high: 115, close: 105)
        let late = candle(minute: 1, high: 130, close: 99, forming: true)

        #expect(CandleMerge.merged([ours], with: [late]) == [ours])
    }

    @Test func mergingTheSameReplyTwiceChangesNothingMore() {
        let ours = [candle(minute: 1), candle(minute: 2, high: 120, volume: 5, forming: true)]
        let rest = [candle(minute: 2, low: 80, volume: 7, forming: true), candle(minute: 3)]

        let once = CandleMerge.merged(ours, with: rest)
        let twice = CandleMerge.merged(once, with: rest)

        #expect(twice == once)
        #expect(once.map(\.openTime) == [1, 2, 3].map { candle(minute: $0).openTime })
    }

    @Test func anEmptyReplyChangesNothing() {
        let ours = [candle(minute: 1), candle(minute: 2, forming: true)]

        #expect(CandleMerge.merged(ours, with: []) == ours)
    }

    @Test func theFirstReplyIsTakenAsItIs() {
        let rest = [candle(minute: 1), candle(minute: 2, forming: true)]

        #expect(CandleMerge.merged([], with: rest) == rest)
    }
}

struct CandleGapTests {
    @Test(arguments: [
        (CandleInterval.oneMinute, 60),
        (.fiveMinutes, 300),
        (.fifteenMinutes, 900),
        (.oneHour, 3_600),
        (.oneDay, 86_400),
    ])
    func aMissingCandleIsFlagged(interval: CandleInterval, seconds: Int) {
        let minutes = seconds / 60
        let whole = [0, 1, 2].map { candle(minute: $0 * minutes) }
        let holed = [whole[0], whole[2]]

        #expect(!CandleMerge.hasGap(whole, interval: interval))
        #expect(CandleMerge.hasGap(holed, interval: interval))
    }

    @Test func fewerThanTwoCandlesHaveNoGap() {
        #expect(!CandleMerge.hasGap([], interval: .oneMinute))
        #expect(!CandleMerge.hasGap([candle(minute: 1)], interval: .oneMinute))
    }
}
