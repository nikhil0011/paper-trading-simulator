import Foundation
import Model

enum CandleMerge {
    /// Matched by open time and returned oldest first. Merging the same reply again changes nothing.
    static func merged(_ current: [Candle], with rest: [Candle]) -> [Candle] {
        var byTime: [Date: Candle] = [:]
        for candle in current {
            byTime[candle.openTime] = candle
        }
        for candle in rest {
            byTime[candle.openTime] = combined(byTime[candle.openTime], with: candle)
        }
        return byTime.values.sorted { $0.openTime < $1.openTime }
    }

    static func hasGap(_ candles: [Candle], interval: CandleInterval) -> Bool {
        zip(candles, candles.dropFirst()).contains {
            $1.openTime.timeIntervalSince($0.openTime) > interval.seconds
        }
    }
}

extension CandleInterval {
    /// How long one candle lasts.
    public var seconds: TimeInterval {
        switch self {
        case .oneMinute: 60
        case .fiveMinutes: 5 * 60
        case .fifteenMinutes: 15 * 60
        case .oneHour: 60 * 60
        case .oneDay: 24 * 60 * 60
        }
    }
}

private extension CandleMerge {
    static func combined(_ ours: Candle?, with rest: Candle) -> Candle {
        guard let ours else {
            return rest
        }
        if !ours.isForming && rest.isForming {
            return ours
        }
        guard
            ours.isForming,
            rest.isForming
        else {
            return rest
        }
        return Candle(
            openTime: rest.openTime,
            open: rest.open,
            high: max(ours.high, rest.high),
            low: min(ours.low, rest.low),
            close: rest.close,
            volume: rest.volume,
            isForming: true
        )
    }
}
