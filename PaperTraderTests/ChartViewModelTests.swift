import Factory
import FactoryTesting
import Foundation
import Market
import Model
import Testing

@testable import PaperTrader

private struct CandleMarket: MarketRepository {
    let count: Int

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
            output.yield(CandleSet(candles: candles, interval: .standard))
            output.finish()
        }
    }

    func prices() -> AsyncStream<PriceState> {
        AsyncStream { $0.finish() }
    }

    func connections() -> AsyncStream<ConnectionState> {
        AsyncStream { $0.finish() }
    }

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
}
