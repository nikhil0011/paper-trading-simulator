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
    var draft: OrderDraft {
        didSet {
            if draft != oldValue {
                tradeFailure = nil
            }
        }
    }
    private(set) var viewState = ViewState<Wallet>.loading
    private(set) var priceState = PriceState.noPrice
    private(set) var connection = ConnectionState.connecting
    private(set) var isSubmitting = false
    private(set) var tradeFailure: LocalizedStringResource?
    private(set) var successMessage: LocalizedStringResource?
    private let priceRefreshInterval: Duration
    private let loaderDuration: Duration

    var portfolioValue: Money? {
        guard
            let wallet,
            let shownPrice = priceState.shownPrice
        else {
            return nil
        }
        return wallet.totalValue(at: shownPrice)
    }

    var blockedReason: BlockedReason? {
        draft.blockedReason(price: priceState, wallet: wallet)
    }
    private var wallet: Wallet? {
        if case .success(let wallet) = viewState {
            wallet
        } else {
            nil
        }
    }

    init(
        priceRefreshInterval: Duration = .milliseconds(250),
        loaderDuration: Duration = .seconds(2),
        locale: Locale = .current
    ) {
        self.priceRefreshInterval = priceRefreshInterval
        self.loaderDuration = loaderDuration
        draft = OrderDraft(locale: locale)
    }

    func onAction(_ action: Action) async {
        switch action {
        case .load:
            await loadWallet()
        case .refresh:
            await loadWallet()
            await market.reload()
        case .watchPrice:
            await watchPrice()
        case .watchConnection:
            await watchConnection()
        case .submit:
            await submit()
        case .dismissSuccess:
            successMessage = nil
        }
    }

    enum Action {
        case load
        case refresh
        case watchPrice
        case watchConnection
        case submit
        case dismissSuccess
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

    private func submit() async {
        guard
            !isSubmitting,
            blockedReason == nil,
            let amount = draft.amount
        else {
            return
        }
        isSubmitting = true
        successMessage = nil
        defer {
            isSubmitting = false
        }
        do {
            let record = try await trading.trade(
                id: UUID(),
                side: draft.side,
                amount: amount,
                shownPrice: priceState.shownPrice
            )
            // MARK: A fake wait, after the trade, so that the loader is seen.
            try? await Task.sleep(for: loaderDuration)
            if case .refused(let reason) = record.status {
                tradeFailure = reason.message
            } else {
                successMessage = draft.side.successMessage
                draft.amountText = ""
            }
            await loadWallet()
        } catch {
            tradeFailure = TradeText.tradeNotSaved
        }
    }

    //MARK: The stream keeps only the newest price, so the pause skips the ones in between.
    private func watchPrice() async {
        for await state in await market.prices() {
            priceState = state
            try? await Task.sleep(for: priceRefreshInterval)
        }
    }

    private func watchConnection() async {
        for await state in await market.connections() {
            connection = state
        }
    }
}
