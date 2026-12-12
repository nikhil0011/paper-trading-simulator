import Foundation
import Model

extension TradeError {
    var message: LocalizedStringResource {
        switch self {
        case .amountNotPositive: TradeText.amountNotPositive
        case .noPrice: TradeText.waitingForPrice
        case .stalePrice: TradeText.priceIsOld
        case .insufficientUSD: TradeText.insufficientUSD
        case .insufficientBTC: TradeText.insufficientBTC
        case .amountTooSmall: TradeText.amountTooSmall
        case .duplicateTrade: TradeText.duplicateTrade
        }
    }
}
