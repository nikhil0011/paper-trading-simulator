import Factory
import FactoryTesting
import Foundation
import Model
import Testing

@testable import PaperTrader

private struct CannotLoad: Error {}

private struct StubTrading: TradingRepository {
    var saved: Result<[TradeRecord], CannotLoad>

    func wallet() -> Wallet {
        .starting
    }

    func trades() throws -> [TradeRecord] {
        try saved.get()
    }

    func trade(
        id: UUID,
        side: TradeSide,
        amount: Decimal,
        shownPrice: Decimal?
    ) throws -> TradeRecord {
        throw CannotLoad()
    }

    func reset() {}
}

private func record(number: Int) -> TradeRecord {
    TradeRecord(
        id: UUID(),
        number: number,
        side: .buy,
        status: .filled,
        btcAmount: nil,
        usdAmount: nil,
        price: nil,
        realisedProfit: nil,
        executedAt: Date()
    )
}

@MainActor
private func viewModel(_ saved: Result<[TradeRecord], CannotLoad>) -> HistoryViewModel {
    Container.shared.tradingRepository.register { StubTrading(saved: saved) }
    return HistoryViewModel()
}

@MainActor
@Suite(.container)
struct HistoryViewModelTests {
    @Test func theNewestTradeIsFirst() async {
        let older = record(number: 1)
        let newer = record(number: 2)
        let model = viewModel(.success([older, newer]))
        #expect(model.viewState == .loading)

        await model.onAction(.load)

        #expect(model.viewState == .success([newer, older]))
    }

    @Test func noTradesShowsTheEmptyState() async {
        let model = viewModel(.success([]))

        await model.onAction(.load)

        #expect(
            model.viewState
                == .empty(
                    EmptyContent(title: HistoryText.empty, message: HistoryText.emptyMessage)
                )
        )
    }

    @Test func aFailedLoadShowsAnError() async {
        let model = viewModel(.failure(CannotLoad()))

        await model.onAction(.load)

        #expect(model.viewState == .error(HistoryText.notLoaded))
    }
}
