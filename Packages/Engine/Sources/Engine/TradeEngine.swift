import Foundation
import Model

public enum TradeError: Error, Equatable {
    case amountNotPositive, noPrice, stalePrice, insufficientUSD, insufficientBTC, amountTooSmall
}

/// Decides every trade. It returns a new wallet or throws, so a refused trade cannot change a balance.
public struct TradeEngine: Sendable {
    private let stalePriceRule: StalePriceRule

    public init(stalePriceRule: StalePriceRule) {
        self.stalePriceRule = stalePriceRule
    }

    public func buy(usd: Decimal, from wallet: Wallet, at snapshot: PriceSnapshot?) throws(TradeError) -> Wallet {
        let spent = Money(usd, .usd).amount
        guard spent > 0 else {
            throw .amountNotPositive
        }
        
        let price = try tradablePrice(snapshot)
        guard spent <= wallet.usdBalance.amount else {
            throw .insufficientUSD
        }
        
        let received = Money(spent / price, .btc).amount
        guard received > 0 else {
            throw .amountTooSmall
        }
        return Wallet(
            usd: wallet.usdBalance.amount - spent,
            btc: wallet.btcBalance.amount + received
        )
    }

    public func sell(btc: Decimal, from wallet: Wallet, at snapshot: PriceSnapshot?) throws(TradeError) -> Wallet {
        let sold = Money(btc, .btc).amount
        guard sold > 0 else {
            throw .amountNotPositive
        }
        
        let price = try tradablePrice(snapshot)
        guard sold <= wallet.btcBalance.amount else {
            throw .insufficientBTC
        }
        
        let received = Money(sold * price, .usd).amount
        // Otherwise a tiny sell would take bitcoin and pay $0.00.
        guard received > 0 else {
            throw .amountTooSmall
        }
        return Wallet(
            usd: wallet.usdBalance.amount + received,
            btc: wallet.btcBalance.amount - sold
        )
    }

    private func tradablePrice(_ snapshot: PriceSnapshot?) throws(TradeError) -> Decimal {
        guard let snapshot, snapshot.price > 0 else {
            throw .noPrice
        }
        guard !stalePriceRule.isStale(snapshot) else {
            throw .stalePrice
        }
        return snapshot.price
    }
}
