import Foundation
import Model

extension TradeSide {
    var title: LocalizedStringResource {
        switch self {
        case .buy: TradeText.buy
        case .sell: TradeText.sell
        }
    }

    var submitTitle: LocalizedStringResource {
        switch self {
        case .buy: TradeText.buyBitcoin
        case .sell: TradeText.sellBitcoin
        }
    }

    var successMessage: LocalizedStringResource {
        switch self {
        case .buy: TradeText.bought
        case .sell: TradeText.sold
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
