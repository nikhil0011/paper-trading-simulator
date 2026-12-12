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
    var side = TradeSide.buy {
        didSet {
            // A number of dollars must not turn into the same number of bitcoin.
            if side != oldValue {
                amountText = ""
            }
        }
    }
    var amountText = "" {
        didSet {
            tradeFailure = nil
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
    private let locale: Locale

    var shownPrice: Decimal? {
        switch priceState {
        case .noPrice: nil
        case .fresh(let snapshot), .stale(let snapshot): snapshot.price
        }
    }
    var isPriceOld: Bool {
        if case .stale = priceState {
            true
        } else {
            false
        }
    }
    var portfolioValue: Money? {
        guard
            case .success(let wallet) = viewState,
            let shownPrice
        else {
            return nil
        }
        return wallet.totalValue(at: shownPrice)
    }

    var amount: Decimal? {
        try? parsedAmount.get()
    }
    var amountError: AmountError? {
        if case .failure(let error) = parsedAmount {
            error
        } else {
            nil
        }
    }
    var blockedReason: BlockedReason? {
        if let amountError {
            return .invalidAmount(amountError)
        }
        guard let amount else {
            return .emptyAmount
        }
        guard amount > 0 else {
            return .refused(.amountNotPositive)
        }
        guard case .fresh = priceState else {
            return .refused(isPriceOld ? .stalePrice : .noPrice)
        }
        guard case .success(let wallet) = viewState else {
            return nil
        }
        switch side {
        case .buy:
            return amount > wallet.usdBalance.amount ? .refused(.insufficientUSD) : nil
        case .sell:
            return amount > wallet.btcBalance.amount ? .refused(.insufficientBTC) : nil
        }
    }
    private var parsedAmount: Result<Decimal?, AmountError> {
        Result { () throws(AmountError) in
            try AmountParser.amount(
                from: amountText,
                decimalPlaces: side.amountCurrency.decimalPlaces,
                locale: locale
            )
        }
    }

    init(
        priceRefreshInterval: Duration = .milliseconds(250),
        loaderDuration: Duration = .seconds(2),
        locale: Locale = .current
    ) {
        self.priceRefreshInterval = priceRefreshInterval
        self.loaderDuration = loaderDuration
        self.locale = locale
    }

    func onAction(_ action: Action) async {
        switch action {
        case .load:
            await loadWallet()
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
            let amount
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
                side: side,
                amount: amount,
                shownPrice: shownPrice
            )
            // MARK: A fake wait, after the trade, so that the loader is seen.
            try? await Task.sleep(for: loaderDuration)
            if case .refused(let reason) = record.status {
                tradeFailure = reason.message
            } else {
                successMessage = side.successMessage
                amountText = ""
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
