import Engine
import Foundation
import Market
import Model
import Persistence

protocol TradingRepository: Sendable {
    func wallet() async throws -> Wallet
    func trades() async throws -> [TradeRecord]
    @discardableResult
    func trade(
        id: UUID,
        side: TradeSide,
        amount: Decimal,
        shownPrice: Decimal?
    ) async throws -> TradeRecord
    func reset() async throws
}

struct LiveTradingRepository: TradingRepository {
    let store: any WalletStore
    let market: any LiveMarket
    var engine = TradeEngine(stalePriceRule: StalePriceRule(time: ContinuousTimeProvider()))
    var date: @Sendable () -> Date = { Date() }

    func wallet() async throws -> Wallet {
        try await store.wallet()
    }

    func trades() async throws -> [TradeRecord] {
        try await store.trades()
    }

    @discardableResult
    func trade(
        id: UUID,
        side: TradeSide,
        amount: Decimal,
        shownPrice: Decimal?
    ) async throws -> TradeRecord {
        let price = await market.priceForTrade()
        let order = TradeOrder(
            id: id,
            side: side,
            amount: amount,
            price: shownPrice,
            date: date()
        )
        return try await store.trade(order) {
            (wallet, completed) throws(TradeError) -> TradeResult in
            switch side {
            case .buy:
                try engine.buy(
                    id: id,
                    usd: amount,
                    from: wallet,
                    at: price,
                    completed: completed
                )
            case .sell:
                try engine.sell(
                    id: id,
                    btc: amount,
                    from: wallet,
                    at: price,
                    completed: completed
                )
            }
        }
    }

    func reset() async throws {
        try await store.reset()
    }
}
