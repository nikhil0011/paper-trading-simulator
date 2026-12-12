import Foundation
import Model

public enum CandleReduction {
    /// Merges neighbours, so a spike survives however far the chart is zoomed out.
    /// Groups are set by the clock, so they stay put as old candles leave.
    public static func reduced(
        _ candles: [Candle],
        by groupSize: Int,
        interval: CandleInterval
    ) -> [Candle] {
        guard groupSize > 1 else {
            return candles
        }
        let span = interval.seconds * Double(groupSize)
        let groups = Dictionary(grouping: candles) {
            ($0.openTime.timeIntervalSince1970 / span).rounded(.down) * span
        }
        return groups.sorted { $0.key < $1.key }.compactMap { start, group in
            merged(group, openingAt: Date(timeIntervalSince1970: start))
        }
    }
}

extension CandleReduction {
    private static func merged(_ group: [Candle], openingAt openTime: Date) -> Candle? {
        guard
            let first = group.first,
            let last = group.last
        else {
            return nil
        }
        return Candle(
            openTime: openTime,
            open: first.open,
            high: group.map(\.high).max() ?? first.high,
            low: group.map(\.low).min() ?? first.low,
            close: last.close,
            volume: group.reduce(0) { $0 + $1.volume },
            isForming: last.isForming
        )
    }
}
