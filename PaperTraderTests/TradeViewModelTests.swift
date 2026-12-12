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
    var connectionStates: [ConnectionState] = []

    func prices() async -> AsyncStream<PriceState> {
        AsyncStream { output in
            states.forEach {
                output.yield($0)
            }
            output.finish()
        }
    }

    func connections() async -> AsyncStream<ConnectionState> {
        AsyncStream { output in
            connectionStates.forEach {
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
    prices: [PriceState] = [],
    connections: [ConnectionState] = []
) -> TradeViewModel {
    let trading = StubTrading(wallets)
    Container.shared.tradingRepository.register { trading }
    Container.shared.marketRepository.register {
        StubMarket(states: prices, connectionStates: connections)
    }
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

        #expect(model.shownPrice == 50_000)
        #expect(!model.isPriceOld)
    }

    @Test func anOldPriceIsShownAndMarkedAsOld() async {
        let model = viewModel(prices: [.fresh(snapshot), .stale(snapshot)])

        await model.onAction(.watchPrice)

        #expect(model.shownPrice == 50_000)
        #expect(model.isPriceOld)
    }

    @Test func theConnectionStateIsShown() async {
        let model = viewModel(connections: [.connected, .reconnecting(attempt: 1)])

        await model.onAction(.watchConnection)

        #expect(model.connection == .reconnecting(attempt: 1))
    }

    @Test func thePortfolioValueAddsTheBitcoinAtThePrice() async {
        let wallet = Wallet(usd: 1_000, btc: 1)
        let model = viewModel(wallets: [.success(wallet)], prices: [.fresh(snapshot)])

        await model.onAction(.load)
        await model.onAction(.watchPrice)

        #expect(model.portfolioValue == Money(51_000, .usd))
    }

    @Test func thereIsNoPortfolioValueWithoutAPrice() async {
        let model = viewModel(prices: [.noPrice])

        await model.onAction(.load)
        await model.onAction(.watchPrice)

        #expect(model.portfolioValue == nil)
    }
    @Test func theAmountIsReadForTheRegion() {
        let model = TradeViewModel(locale: Locale(identifier: "de_DE"))

        model.amountText = "1.234,5"

        #expect(model.amount == Decimal(string: "1234.5"))
        #expect(model.amountError == nil)
    }

    @Test func theSideDecidesHowManyDecimalPlacesAreAllowed() {
        let model = TradeViewModel(locale: Locale(identifier: "en_US"))

        model.amountText = "0.001"
        #expect(model.amountError == .tooManyDecimalPlaces)

        model.side = .sell
        model.amountText = "0.001"
        #expect(model.amountError == nil)
    }

    @Test func changingTheSideClearsTheAmount() {
        let model = TradeViewModel()
        model.amountText = "100"

        model.side = .sell

        #expect(model.amountText.isEmpty)
    }
}
