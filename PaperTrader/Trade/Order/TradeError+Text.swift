import Foundation
import Model

extension TradeError {
    var message: LocalizedStringResource {
        switch self {
        case .amountNotPositive: .tradeAmountNotPositive
        case .noPrice: .tradeWaitingForPrice
        case .stalePrice: .tradePriceIsOld
        case .insufficientUSD: .tradeInsufficientUSD
        case .insufficientBTC: .tradeInsufficientBTC
        case .amountTooSmall: .tradeAmountTooSmall
        case .duplicateTrade: .tradeDuplicateTrade
        }
    }
}
