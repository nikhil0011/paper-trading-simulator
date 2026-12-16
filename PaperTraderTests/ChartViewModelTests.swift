import Factory
import FactoryTesting
import Foundation
import Market
import Model
import Testing

@testable import PaperTrader

private struct CandleMarket: MarketRepository {
    let count: Int
    var loadFailed = false

    func candles() -> AsyncStream<CandleSet> {
        let candles = (0..<count).map { minute in
            Candle(
                openTime: Date(timeIntervalSince1970: TimeInterval(minute) * 60),
                open: 1,
                high: 1,
                low: 1,
                close: 1,
                volume: 1,
                isForming: false
            )
        }
        return AsyncStream { output in
            output.yield(
                CandleSet(candles: candles, interval: .standard, loadFailed: loadFailed)
            )
            output.finish()
        }
    }

    func prices() -> AsyncStream<PriceState> {
        AsyncStream { $0.finish() }
    }

    func connections() -> AsyncStream<ConnectionState> {
        AsyncStream { $0.finish() }
    }

    func select(_ interval: CandleInterval) {}

    func reload() {}

    func resume() {}

    func pause() {}
}

@MainActor
@Suite(.container)
struct ChartViewModelTests {
    @Test func theChartStartsAtTheNewestCandles() async {
        Container.shared.marketRepository.register { CandleMarket(count: 100) }
        let model = ChartViewModel()

        await model.onAction(.watchCandles)

        #expect(model.candles.count == 100)
        #expect(model.window.newest == Date(timeIntervalSince1970: 99 * 60))
        #expect(model.window.isAtLatest)
    }

    @Test func aPinchIsMeasuredFromWhereItBegan() async {
        Container.shared.marketRepository.register { CandleMarket(count: 100) }
        let model = ChartViewModel()

        await model.onAction(.zoom(1.5))
        await model.onAction(.zoom(2))
        #expect(model.window.count == 30)

        await model.onAction(.endZoom)
        await model.onAction(.zoom(0.5))
        #expect(model.window.count == 60)
    }
    @Test func theCandleNearestTheFingerIsSelected() async {
        Container.shared.marketRepository.register { CandleMarket(count: 10) }
        let model = ChartViewModel()
        await model.onAction(.watchCandles)
        #expect(model.selectedCandle == nil)

        model.selectedTime = Date(timeIntervalSince1970: 3 * 60 + 40)

        #expect(model.selectedCandle?.openTime == Date(timeIntervalSince1970: 4 * 60))
    }

    @Test func nothingIsSelectedAwayFromTheCandles() async {
        Container.shared.marketRepository.register { CandleMarket(count: 10) }
        let model = ChartViewModel()
        await model.onAction(.watchCandles)

        model.selectedTime = Date(timeIntervalSince1970: 3_600)

        #expect(model.selectedCandle == nil)
    }
    @Test func pickingAnIntervalEmptiesTheChartUntilItsCandlesArrive() async {
        Container.shared.marketRepository.register { CandleMarket(count: 10) }
        let model = ChartViewModel()
        await model.onAction(.watchCandles)

        await model.onAction(.select(.oneHour))

        #expect(model.window.interval == .oneHour)
        #expect(model.candles.isEmpty)

        // The stub only has one-minute candles, which are now the wrong ones.
        await model.onAction(.watchCandles)
        #expect(model.candles.isEmpty)
    }

    @Test func aFailedLoadShowsAnErrorAndCanBeTriedAgain() async {
        Container.shared.marketRepository.register { CandleMarket(count: 0, loadFailed: true) }
        let model = ChartViewModel()

        await model.onAction(.watchCandles)
        #expect(model.viewState == .error(ChartText.notLoaded))
        await model.onAction(.reload)

        #expect(model.viewState == .loading)
    }

    @Test func anEmptyHistoryIsNotAnError() async {
        Container.shared.marketRepository.register { CandleMarket(count: 0) }
        let model = ChartViewModel()

        await model.onAction(.watchCandles)

        #expect(model.viewState == .empty(EmptyContent(title: ChartText.noCandles)))
    }
}
