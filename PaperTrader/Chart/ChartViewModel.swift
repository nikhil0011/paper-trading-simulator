import Factory
import Foundation
import Market
import Model
import Observation

@MainActor
@Observable
final class ChartViewModel {
    @ObservationIgnored @Injected(\.marketRepository) private var market
    var window = ChartWindow(interval: .standard)
    var selectedTime: Date?
    private(set) var viewState = ViewState<[Candle]>.loading
    private var countBeforeZoom: Int?
    // Nil until the user picks one: until then the chart shows what `Market` sends.
    private var chosenInterval: CandleInterval?

    var candles: [Candle] {
        if case .success(let candles) = viewState {
            candles
        } else {
            []
        }
    }

    var drawnCandles: [Candle] {
        CandleReduction.reduced(candles, by: window.groupSize, interval: window.interval)
    }

    // The candle nearest the finger, or none where the history has a hole.
    var selectedCandle: Candle? {
        guard let selectedTime else {
            return nil
        }
        let distance = { (candle: Candle) in
            abs(candle.openTime.timeIntervalSince(selectedTime))
        }
        let nearest = drawnCandles.min { distance($0) < distance($1) }
        return nearest.flatMap { distance($0) <= window.drawnSeconds ? $0 : nil }
    }

    func onAction(_ action: Action) async {
        switch action {
        case .watchCandles:
            await watchCandles()
        case .zoom(let magnification):
            zoom(by: magnification)
        case .endZoom:
            countBeforeZoom = nil
        case .showLatest:
            window.showLatest()
        case .select(let interval):
            await select(interval)
        case .reload:
            viewState = .loading
            await market.reload()
        }
    }

    enum Action {
        case watchCandles
        case zoom(Double)
        case endZoom
        case showLatest
        case select(CandleInterval)
        case reload
    }
}

extension ChartViewModel {
    private func watchCandles() async {
        for await set in await market.candles() {
            // A set for the interval the user just left can still be on its way.
            if let chosenInterval, set.interval != chosenInterval {
                continue
            }
            if set.interval != window.interval {
                window = ChartWindow(interval: set.interval)
            }
            viewState = state(of: set)
            if let newest = set.candles.last {
                window.update(newest: newest.openTime)
            }
        }
    }

    private func state(of set: CandleSet) -> ViewState<[Candle]> {
        if !set.candles.isEmpty {
            .success(set.candles)
        } else if set.loadFailed {
            .error(ChartText.notLoaded)
        } else {
            .empty(EmptyContent(title: ChartText.noCandles))
        }
    }

    private func select(_ interval: CandleInterval) async {
        guard interval != window.interval else {
            return
        }
        chosenInterval = interval
        window = ChartWindow(interval: interval)
        viewState = .loading
        selectedTime = nil
        await market.select(interval)
    }

    // A pinch reports how far it is from where it began, not from the last report.
    private func zoom(by magnification: Double) {
        guard magnification > 0 else {
            return
        }
        let count = countBeforeZoom ?? window.count
        countBeforeZoom = count
        window.zoom(to: Int((Double(count) / magnification).rounded()))
    }
}
