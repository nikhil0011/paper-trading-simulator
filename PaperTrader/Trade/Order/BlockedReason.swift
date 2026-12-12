import Foundation
import Model

enum BlockedReason: Equatable {
    case emptyAmount
    case invalidAmount(AmountError)
    case refused(TradeError)

    var message: LocalizedStringResource {
        switch self {
        case .emptyAmount: TradeText.enterAmount
        case .invalidAmount(let error): error.message
        case .refused(let error): error.message
        }
    }
}
