import Foundation
import Model

extension TradeSide {
    var title: LocalizedStringResource {
        switch self {
        case .buy: TradeText.buy
        case .sell: TradeText.sell
        }
    }

    var amountLabel: LocalizedStringResource {
        switch self {
        case .buy: TradeText.amountInUSD
        case .sell: TradeText.amountInBTC
        }
    }

    var amountCurrency: Currency {
        switch self {
        case .buy: .usd
        case .sell: .btc
        }
    }
}
