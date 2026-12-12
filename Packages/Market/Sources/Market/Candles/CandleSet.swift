import Model

public struct CandleSet: Equatable, Sendable {
    public let candles: [Candle]
    public let hasGap: Bool
    public let interval: CandleInterval

    public init(candles: [Candle], interval: CandleInterval) {
        self.candles = candles
        self.interval = interval
        hasGap = CandleMerge.hasGap(candles, interval: interval)
    }
}
