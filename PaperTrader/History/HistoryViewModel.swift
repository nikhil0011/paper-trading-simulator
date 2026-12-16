import Factory
import Model
import Observation

@MainActor
@Observable
final class HistoryViewModel {
    @ObservationIgnored @Injected(\.tradingRepository) private var trading
    private(set) var viewState = ViewState<[TradeRecord]>.loading

    func onAction(_ action: Action) async {
        switch action {
        case .load:
            await load()
        }
    }

    enum Action {
        case load
    }
}

extension HistoryViewModel {
    private func load() async {
        do {
            let trades = try await trading.trades()
            viewState =
                trades.isEmpty
                ? .empty(EmptyContent(title: HistoryText.empty, message: HistoryText.emptyMessage))
                : .success(trades.reversed())
        } catch {
            viewState = .error(HistoryText.notLoaded)
        }
    }
}
