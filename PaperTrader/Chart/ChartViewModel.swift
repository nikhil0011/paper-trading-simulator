import Factory
import Model
import Observation

@MainActor
@Observable
final class ChartViewModel {
    static let shownCount = 60

    @ObservationIgnored @Injected(\.marketRepository) private var market
    private(set) var candles: [Candle] = []

    func onAction(_ action: Action) async {
        switch action {
        case .watchCandles:
            await watchCandles()
        }
    }

    enum Action {
        case watchCandles
    }
}

extension ChartViewModel {
    private func watchCandles() async {
        for await set in await market.candles() {
            candles = Array(set.candles.suffix(Self.shownCount))
        }
    }
}
