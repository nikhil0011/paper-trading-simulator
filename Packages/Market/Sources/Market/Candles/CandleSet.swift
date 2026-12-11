import Model

public struct CandleSet: Equatable, Sendable {
    public let candles: [Candle]
    public let hasGap: Bool

    init(candles: [Candle], interval: CandleInterval) {
        self.candles = candles
        hasGap = CandleMerge.hasGap(candles, interval: interval)
    }
}
