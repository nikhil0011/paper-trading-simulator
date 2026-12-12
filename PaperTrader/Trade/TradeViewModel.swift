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
    var amountText = ""
    private(set) var viewState = ViewState<Wallet>.loading
    private(set) var priceState = PriceState.noPrice
    private(set) var connection = ConnectionState.connecting
    private let priceRefreshInterval: Duration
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
    private var parsedAmount: Result<Decimal?, AmountError> {
        Result { () throws(AmountError) in
            try AmountParser.amount(
                from: amountText,
                decimalPlaces: side.amountCurrency.decimalPlaces,
                locale: locale
            )
        }
    }

    init(priceRefreshInterval: Duration = .milliseconds(250), locale: Locale = .current) {
        self.priceRefreshInterval = priceRefreshInterval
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
        }
    }

    enum Action {
        case load
        case watchPrice
        case watchConnection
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

    private func watchConnection() async {
        for await state in await market.connections() {
            connection = state
        }
    }
}
