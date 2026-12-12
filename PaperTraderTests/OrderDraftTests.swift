import Foundation
import Market
import Model
import Testing

@testable import PaperTrader

private let english = Locale(identifier: "en_US")

struct OrderDraftTests {
    @Test func theAmountIsReadForTheRegion() {
        var draft = OrderDraft(locale: Locale(identifier: "de_DE"))

        draft.amountText = "1.234,5"

        #expect(draft.amount == Decimal(string: "1234.5"))
        #expect(draft.amountError == nil)
    }

    @Test func theSideDecidesHowManyDecimalPlacesAreAllowed() {
        var draft = OrderDraft(locale: english)

        draft.amountText = "0.001"
        #expect(draft.amountError == .tooManyDecimalPlaces)

        draft.side = .sell
        draft.amountText = "0.001"
        #expect(draft.amountError == nil)
    }

    @Test func changingTheSideClearsTheAmount() {
        var draft = OrderDraft(locale: english)
        draft.amountText = "100"

        draft.side = .sell

        #expect(draft.amountText.isEmpty)
    }

    @Test func moreBitcoinThanTheWalletHoldsCannotBeSold() {
        var draft = OrderDraft(locale: english)
        draft.side = .sell
        draft.amountText = "2"
        let price = PriceState.fresh(PriceSnapshot(price: 50_000, receivedAt: .now))

        let reason = draft.blockedReason(price: price, wallet: Wallet(usd: 0, btc: 1))

        #expect(reason == .refused(.insufficientBTC))
    }
}
