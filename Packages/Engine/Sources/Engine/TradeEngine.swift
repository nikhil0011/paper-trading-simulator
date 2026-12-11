import Foundation
import Model

public enum TradeError: Error, Equatable {
    case amountNotPositive, noPrice, stalePrice, insufficientUSD,
        insufficientBTC, amountTooSmall, duplicateTrade
}

public struct TradeResult: Equatable, Sendable {
    public let id: UUID
    public let wallet: Wallet
    /// Only a sell realises profit or loss; a buy has none.
    public let realisedProfit: Money?
}

/// Decides every trade. It returns a new wallet or throws, so a refused trade
/// cannot change a balance.
public struct TradeEngine: Sendable {
    private let stalePriceRule: StalePriceRule

    public init(stalePriceRule: StalePriceRule) {
        self.stalePriceRule = stalePriceRule
    }

    public func buy(
        id: UUID,
        usd: Decimal,
        from wallet: Wallet,
        at snapshot: PriceSnapshot?,
        completed: Set<UUID>
    ) throws(TradeError) -> TradeResult {
        guard !completed.contains(id) else {
            throw .duplicateTrade
        }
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
        let held = wallet.btcBalance.amount
        let averageCost =
            (held * wallet.averageCost + received * price) / (held + received)
        let after = Wallet(
            usd: wallet.usdBalance.amount - spent,
            btc: held + received,
            averageCost: averageCost
        )
        return TradeResult(id: id, wallet: after, realisedProfit: nil)
    }

    public func sell(
        id: UUID,
        btc: Decimal,
        from wallet: Wallet,
        at snapshot: PriceSnapshot?,
        completed: Set<UUID>
    ) throws(TradeError) -> TradeResult {
        guard !completed.contains(id) else {
            throw .duplicateTrade
        }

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
        let after = Wallet(
            usd: wallet.usdBalance.amount + received,
            btc: wallet.btcBalance.amount - sold,
            averageCost: wallet.averageCost
        )
        return TradeResult(
            id: id,
            wallet: after,
            realisedProfit: Money((price - wallet.averageCost) * sold, .usd)
        )
    }

    public func unrealisedProfit(
        of wallet: Wallet,
        at price: Decimal
    ) -> Money {
        Money((price - wallet.averageCost) * wallet.btcBalance.amount, .usd)
    }

    private func tradablePrice(
        _ snapshot: PriceSnapshot?
    ) throws(TradeError) -> Decimal {
        guard
            let snapshot,
            snapshot.price > 0
        else {
            throw .noPrice
        }
        guard !stalePriceRule.isStale(snapshot) else {
            throw .stalePrice
        }
        return snapshot.price
    }
}
