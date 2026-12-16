import Foundation

extension AmountError {
    var message: LocalizedStringResource {
        switch self {
        case .notANumber: .tradeNotANumber
        case .tooManyDecimalPlaces: .tradeTooManyDecimalPlaces
        }
    }
}
