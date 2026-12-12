import Factory
import Model
import Observation

@MainActor
@Observable
final class ChartViewModel {
    @ObservationIgnored @Injected(\.marketRepository) private var market
    var window = ChartWindow(interval: .standard)
    private(set) var candles: [Candle] = []
    private var countBeforeZoom: Int?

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
        }
    }

    enum Action {
        case watchCandles
        case zoom(Double)
        case endZoom
        case showLatest
    }
}

extension ChartViewModel {
    private func watchCandles() async {
        for await set in await market.candles() {
            candles = set.candles
            if let newest = set.candles.last {
                window.update(newest: newest.openTime)
            }
        }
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
