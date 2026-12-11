/// How much time one candle covers. The raw values are what the exchange expects.
public enum CandleInterval: String, CaseIterable, Sendable {
    case oneMinute = "1m"
    case fiveMinutes = "5m"
    case fifteenMinutes = "15m"
    case oneHour = "1h"
    case oneDay = "1d"

    public static let standard = CandleInterval.oneMinute
}
