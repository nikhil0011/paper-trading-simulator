import Model
import SwiftUI

struct TradeContentView: View {
    let wallet: Wallet
    let model: TradeViewModel

    var body: some View {
        VStack(spacing: Spacing.xxxl) {
            PriceHeader(
                price: model.priceState.shownPrice,
                isOld: model.priceState.isOld,
                connection: model.connection
            )
            BalanceCard(wallet: wallet, portfolioValue: model.portfolioValue)
            OrderForm(model: model)
        }
    }
}

#if DEBUG
    #Preview("Ready to buy") {
        TradePreview(amount: "100") { model in
            ScrollView {
                TradeContentView(wallet: .preview, model: model)
                    .padding(Spacing.xl)
            }
            .background(Color(.screenBackground))
        }
    }
#endif
