import Foundation
import Model

extension TradeSide {
    var title: LocalizedStringResource {
        switch self {
        case .buy: .tradeBuy
        case .sell: .tradeSell
        }
    }

    var submitTitle: LocalizedStringResource {
        switch self {
        case .buy: .tradeBuyBitcoin
        case .sell: .tradeSellBitcoin
        }
    }

    var successMessage: LocalizedStringResource {
        switch self {
        case .buy: .tradeBought
        case .sell: .tradeSold
        }
    }

    var amountLabel: LocalizedStringResource {
        switch self {
        case .buy: .tradeAmountInUSD
        case .sell: .tradeAmountInBTC
        }
    }

    var amountCurrency: Currency {
        switch self {
        case .buy: .usd
        case .sell: .btc
        }
    }
}
