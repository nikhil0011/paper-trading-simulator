import Model

extension CandleInterval {
    var exchangeCode: String {
        switch self {
        case .oneMinute: "1m"
        case .fiveMinutes: "5m"
        case .fifteenMinutes: "15m"
        case .oneHour: "1h"
        case .oneDay: "1d"
        }
    }
}
