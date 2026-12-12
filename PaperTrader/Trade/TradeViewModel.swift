import Factory
import Foundation
import Market
import Model
import Observation

@MainActor
@Observable
final class TradeViewModel {
    @ObservationIgnored @Injected(\.tradingRepository) private var trading
    @ObservationIgnored @Injected(\.marketRepository) private var market
    private(set) var viewState = ViewState<Wallet>.loading
    private(set) var priceState = PriceState.noPrice
    private let priceRefreshInterval: Duration

    var livePrice: Decimal? {
        guard case .fresh(let snapshot) = priceState else {
            return nil
        }
        return snapshot.price
    }

    init(priceRefreshInterval: Duration = .milliseconds(250)) {
        self.priceRefreshInterval = priceRefreshInterval
    }

    func onAction(_ action: Action) async {
        switch action {
        case .load:
            await loadWallet()
        case .watchPrice:
            await watchPrice()
        }
    }

    enum Action {
        case load
        case watchPrice
    }
}

extension TradeViewModel {
    private func loadWallet() async {
        do {
            let wallet = try await trading.wallet()
            viewState = .success(wallet)
        } catch {
            viewState = .error(TradeText.walletNotOpened)
        }
    }

    // The stream keeps only the newest price, so the pause skips the ones in between.
    private func watchPrice() async {
        for await state in await market.prices() {
            priceState = state
            try? await Task.sleep(for: priceRefreshInterval)
        }
    }
}
