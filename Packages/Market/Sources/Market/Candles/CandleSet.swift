import Model

public struct CandleSet: Equatable, Sendable {
    public let candles: [Candle]
    public let hasGap: Bool
    public let interval: CandleInterval
    /// The history could not be loaded and none is saved.
    public let loadFailed: Bool

    public init(candles: [Candle], interval: CandleInterval, loadFailed: Bool = false) {
        self.candles = candles
        self.interval = interval
        self.loadFailed = loadFailed
        hasGap = CandleMerge.hasGap(candles, interval: interval)
    }
}
