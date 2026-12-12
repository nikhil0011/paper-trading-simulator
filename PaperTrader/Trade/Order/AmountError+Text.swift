import Foundation

extension AmountError {
    var message: LocalizedStringResource {
        switch self {
        case .notANumber: TradeText.notANumber
        case .tooManyDecimalPlaces: TradeText.tooManyDecimalPlaces
        }
    }
}
