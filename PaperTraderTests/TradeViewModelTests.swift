import Factory
import FactoryTesting
import Foundation
import Market
import Model
import Testing

@testable import PaperTrader

private struct CannotOpen: Error {}

private actor StubTrading: TradingRepository {
    private(set) var amounts: [Decimal] = []
    private var wallets: [Result<Wallet, CannotOpen>]
    private let status: TradeStatus?

    init(_ wallets: [Result<Wallet, CannotOpen>], status: TradeStatus? = nil) {
        self.wallets = wallets
        self.status = status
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
    ) async throws -> TradeRecord {
        amounts.append(amount)
        await Task.yield()
        guard let status else {
            throw CannotOpen()
        }
        return TradeRecord(
            id: id,
            number: amounts.count,
            side: side,
            status: status,
            btcAmount: nil,
            usdAmount: nil,
            price: shownPrice,
            realisedProfit: nil,
            executedAt: Date()
        )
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
    return TradeViewModel(priceRefreshInterval: .zero, loaderDuration: .zero)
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
    @Test func theButtonSaysWhyItIsDisabled() async {
        let model = viewModel(prices: [.fresh(snapshot)])
        await model.onAction(.load)
        #expect(model.blockedReason == .emptyAmount)

        model.amountText = "100"
        #expect(model.blockedReason == .refused(.noPrice))

        await model.onAction(.watchPrice)
        #expect(model.blockedReason == nil)

        model.amountText = "20000"
        #expect(model.blockedReason == .refused(.insufficientUSD))
    }

    @Test func aFilledTradeClearsTheAmount() async {
        let trading = StubTrading([.success(.starting), .success(.starting)], status: .filled)
        let model = await readyToBuy(trading)

        await model.onAction(.submit)

        #expect(model.amountText.isEmpty)
        #expect(model.tradeFailure == nil)
        #expect(model.successMessage == TradeText.bought)

        await model.onAction(.dismissSuccess)
        #expect(model.successMessage == nil)
    }

    @Test func aRefusedTradeSaysWhyAndKeepsTheAmount() async {
        let trading = StubTrading(
            [.success(.starting), .success(.starting)],
            status: .refused(.stalePrice)
        )
        let model = await readyToBuy(trading)

        await model.onAction(.submit)

        #expect(model.amountText == "100")
        #expect(model.successMessage == nil)
        #expect(model.tradeFailure == TradeError.stalePrice.message)
    }

    @Test func aSecondTapWhileTradingDoesNotTradeAgain() async {
        let trading = StubTrading([.success(.starting), .success(.starting)], status: .filled)
        let model = await readyToBuy(trading)

        async let first: Void = model.onAction(.submit)
        async let second: Void = model.onAction(.submit)
        _ = await (first, second)

        #expect(await trading.amounts == [100])
    }
}

@MainActor
private func readyToBuy(_ trading: StubTrading) async -> TradeViewModel {
    let snapshot = PriceSnapshot(price: 50_000, receivedAt: .now)
    Container.shared.tradingRepository.register { trading }
    Container.shared.marketRepository.register { StubMarket(states: [.fresh(snapshot)]) }
    let model = TradeViewModel(priceRefreshInterval: .zero, loaderDuration: .zero)
    await model.onAction(.load)
    await model.onAction(.watchPrice)
    model.amountText = "100"
    return model
}
