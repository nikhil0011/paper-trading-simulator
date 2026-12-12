import Factory
import FactoryTesting
import Foundation
import Market
import Model
import Testing

@testable import PaperTrader

private struct CannotOpen: Error {}

private actor StubTrading: TradingRepository {
    private var wallets: [Result<Wallet, CannotOpen>]

    init(_ wallets: [Result<Wallet, CannotOpen>]) {
        self.wallets = wallets
    }

    func wallet() throws -> Wallet {
        try wallets.removeFirst().get()
    }

    func trades() -> [TradeRecord] {
        []
    }

    func trade(
        id: UUID,
        side: TradeSide,
        amount: Decimal,
        shownPrice: Decimal?
    ) throws -> TradeRecord {
        throw CannotOpen()
    }

    func reset() {}
}

private struct StubMarket: MarketRepository {
    var states: [PriceState] = []

    func prices() async -> AsyncStream<PriceState> {
        AsyncStream { output in
            states.forEach {
                output.yield($0)
            }
            output.finish()
        }
    }

    func candles() async -> AsyncStream<CandleSet> {
        AsyncStream { $0.finish() }
    }

    func resume() async {}

    func pause() async {}
}

private let snapshot = PriceSnapshot(price: 50_000, receivedAt: .now)

@MainActor
private func viewModel(
    wallets: [Result<Wallet, CannotOpen>] = [.success(.starting)],
    prices: [PriceState] = []
) -> TradeViewModel {
    let trading = StubTrading(wallets)
    Container.shared.tradingRepository.register { trading }
    Container.shared.marketRepository.register { StubMarket(states: prices) }
    return TradeViewModel(priceRefreshInterval: .zero)
}

@MainActor
@Suite(.container)
struct TradeViewModelTests {
    @Test func aLoadShowsTheBalances() async {
        let model = viewModel()
        #expect(model.viewState == .loading)

        await model.onAction(.load)

        #expect(model.viewState == .success(.starting))
    }

    @Test func aFailedLoadShowsAnErrorAndCanBeTriedAgain() async {
        let model = viewModel(wallets: [.failure(CannotOpen()), .success(.starting)])

        await model.onAction(.load)
        #expect(model.viewState == .error(TradeText.walletNotOpened))
        await model.onAction(.load)

        #expect(model.viewState == .success(.starting))
    }

    @Test func theLivePriceIsShown() async {
        let model = viewModel(prices: [.noPrice, .fresh(snapshot)])

        await model.onAction(.watchPrice)

        #expect(model.livePrice == 50_000)
    }

    @Test func anOldPriceIsNotShownAsLive() async {
        let model = viewModel(prices: [.fresh(snapshot), .stale(snapshot)])

        await model.onAction(.watchPrice)

        #expect(model.livePrice == nil)
    }
}
