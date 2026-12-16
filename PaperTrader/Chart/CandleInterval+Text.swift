import Foundation
import Model

extension CandleInterval {
    var title: LocalizedStringResource {
        switch self {
        case .oneMinute: ChartText.oneMinute
        case .fiveMinutes: ChartText.fiveMinutes
        case .fifteenMinutes: ChartText.fifteenMinutes
        case .oneHour: ChartText.oneHour
        case .oneDay: ChartText.oneDay
        }
    }

    var spokenTitle: LocalizedStringResource {
        switch self {
        case .oneMinute: ChartText.oneMinuteSpoken
        case .fiveMinutes: ChartText.fiveMinutesSpoken
        case .fifteenMinutes: ChartText.fifteenMinutesSpoken
        case .oneHour: ChartText.oneHourSpoken
        case .oneDay: ChartText.oneDaySpoken
        }
    }
}
