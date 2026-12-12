import Foundation
import Market
import Model

struct OrderDraft: Equatable {
    var amountText = ""
    let locale: Locale
    
    var side = TradeSide.buy {
        didSet {
            // A number of dollars must not turn into the same number of bitcoin.
            if side != oldValue {
                amountText = ""
            }
        }
    }
    var amount: Decimal? {
        try? parsedAmount.get()
    }
    var amountError: AmountError? {
        if case .failure(let error) = parsedAmount {
            error
        } else {
            nil
        }
    }
    
    private var parsedAmount: Result<Decimal?, AmountError> {
        Result { () throws(AmountError) in
            try AmountParser.amount(
                from: amountText,
                decimalPlaces: side.amountCurrency.decimalPlaces,
                locale: locale
            )
        }
    }

    init(locale: Locale = .current) {
        self.locale = locale
    }

    func blockedReason(price: PriceState, wallet: Wallet?) -> BlockedReason? {
        if let amountError {
            return .invalidAmount(amountError)
        }
        guard let amount else {
            return .emptyAmount
        }
        guard amount > 0 else {
            return .refused(.amountNotPositive)
        }
        guard case .fresh = price else {
            return .refused(price.isOld ? .stalePrice : .noPrice)
        }
        guard let wallet else {
            return nil
        }
        switch side {
        case .buy:
            return amount > wallet.usdBalance.amount ? .refused(.insufficientUSD) : nil
        case .sell:
            return amount > wallet.btcBalance.amount ? .refused(.insufficientBTC) : nil
        }
    }
}
