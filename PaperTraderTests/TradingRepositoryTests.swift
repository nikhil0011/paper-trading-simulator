import Foundation
import Market
import Model
import Persistence
import Testing

@testable import PaperTrader

private struct FakeMarket: LiveMarket {
    var price: PriceSnapshot?
    let candles = AsyncStream<CandleSet> { $0.finish() }
    let prices = AsyncStream<PriceState> { $0.finish() }
    let connections = AsyncStream<ConnectionState> { $0.finish() }

    func select(_ interval: CandleInterval) {}

    func reload() async {}

    func resume() async {}

    func pause() async {}

    func priceForTrade() async -> PriceSnapshot? {
        price
    }
}

private func repository(
    price: Decimal?,
    wallet: Wallet = .starting
) -> LiveTradingRepository {
    let snapshot = price.map { PriceSnapshot(price: $0, receivedAt: .now) }
    return LiveTradingRepository(
        store: InMemoryWalletStore(wallet: wallet),
        market: FakeMarket(price: snapshot)
    )
}

struct TradingRepositoryTests {
    @Test func aBuyFillsAtTheLivePriceAndNotTheOneOnScreen() async throws {
        let repository = repository(price: 50_000)

        let record = try await repository.trade(
            id: UUID(),
            side: .buy,
            amount: 1_000,
            shownPrice: 49_000
        )

        #expect(record.status == .filled)
        #expect(record.price == 50_000)
        let wallet = try await repository.wallet()
        #expect(wallet.usdBalance == Money(9_000, .usd))
        #expect(wallet.btcBalance == Money(Decimal(2) / 100, .btc))
    }

    @Test func aSellPaysDollarsForTheBitcoin() async throws {
        let repository = repository(price: 50_000, wallet: Wallet(usd: 0, btc: 1))

        try await repository.trade(id: UUID(), side: .sell, amount: 1, shownPrice: nil)

        let wallet = try await repository.wallet()
        #expect(wallet.usdBalance == Money(50_000, .usd))
        #expect(wallet.btcBalance == Money(0, .btc))
    }

    @Test func aTradeWithoutAFreshPriceIsSavedAsRefused() async throws {
        let repository = repository(price: nil)

        let record = try await repository.trade(
            id: UUID(),
            side: .buy,
            amount: 1_000,
            shownPrice: 49_000
        )

        #expect(record.status == .refused(.noPrice))
        #expect(try await repository.trades() == [record])
        #expect(try await repository.wallet() == .starting)
    }

    @Test func theSameTradeIsNeverMadeTwice() async throws {
        let repository = repository(price: 50_000)
        let id = UUID()
        try await repository.trade(id: id, side: .buy, amount: 1_000, shownPrice: nil)

        await #expect(throws: TradeError.duplicateTrade) {
            try await repository.trade(id: id, side: .buy, amount: 1_000, shownPrice: nil)
        }

        #expect(try await repository.trades().count == 1)
    }

    @Test func aResetRestoresTheStartingWalletAndClearsTheHistory() async throws {
        let repository = repository(price: 50_000)
        try await repository.trade(id: UUID(), side: .buy, amount: 1_000, shownPrice: nil)

        try await repository.reset()

        #expect(try await repository.wallet() == .starting)
        #expect(try await repository.trades().isEmpty)
    }
}
