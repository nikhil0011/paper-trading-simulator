import Model
import SwiftUI

struct TradeView: View {
    @State private var model: TradeViewModel

    private var price: some View {
        LabeledContent {
            if let livePrice = model.livePrice {
                Text(verbatim: DisplayFormat.usd(livePrice))
                    .monospacedDigit()
            } else {
                Text(verbatim: TradeText.missingValue)
                    .accessibilityLabel(Text(TradeText.noLivePrice))
            }
        } label: {
            Text(TradeText.btcPrice)
        }
        .font(.title2)
    }

    var body: some View {
        ScreenContainer(
            state: model.viewState,
            reload: {
                await model.onAction(.load)
            },
            content: balances
        )
        .task {
            await model.onAction(.load)
        }
        .task {
            await model.onAction(.watchPrice)
        }
    }

    init(model: TradeViewModel = TradeViewModel()) {
        _model = State(initialValue: model)
    }
}

extension TradeView {
    private func balances(_ wallet: Wallet) -> some View {
        VStack(spacing: Spacing.l) {
            price
            balanceRow(TradeText.usdBalance, DisplayFormat.usd(wallet.usdBalance.amount))
            balanceRow(TradeText.btcBalance, DisplayFormat.btc(wallet.btcBalance.amount))
        }
    }

    private func balanceRow(_ title: LocalizedStringResource, _ value: String) -> some View {
        LabeledContent {
            Text(verbatim: value)
        } label: {
            Text(title)
        }
    }
}
