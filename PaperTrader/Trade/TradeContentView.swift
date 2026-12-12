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
            ChartView()
            BalanceCard(wallet: wallet, portfolioValue: model.portfolioValue)
            OrderForm(model: model)
        }
    }
}
