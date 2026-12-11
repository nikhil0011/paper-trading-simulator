/// How much time one candle covers.
public enum CandleInterval: CaseIterable, Sendable {
    case oneMinute
    case fiveMinutes
    case fifteenMinutes
    case oneHour
    case oneDay

    public static let standard = CandleInterval.oneMinute
}
