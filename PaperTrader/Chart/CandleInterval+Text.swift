import Foundation
import Model

extension CandleInterval {
    var title: LocalizedStringResource {
        switch self {
        case .oneMinute: .chartOneMinute
        case .fiveMinutes: .chartFiveMinutes
        case .fifteenMinutes: .chartFifteenMinutes
        case .oneHour: .chartOneHour
        case .oneDay: .chartOneDay
        }
    }

    var spokenTitle: LocalizedStringResource {
        switch self {
        case .oneMinute: .chartOneMinuteSpoken
        case .fiveMinutes: .chartFiveMinutesSpoken
        case .fifteenMinutes: .chartFifteenMinutesSpoken
        case .oneHour: .chartOneHourSpoken
        case .oneDay: .chartOneDaySpoken
        }
    }
}
