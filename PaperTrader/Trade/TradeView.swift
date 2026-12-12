import Model
import SwiftUI

struct TradeView: View {
    @State private var model: TradeViewModel

    private var price: some View {
        LabeledContent {
            if let shownPrice = model.shownPrice {
                Text(verbatim: DisplayFormat.usd(shownPrice))
                    .monospacedDigit()
                    .foregroundStyle(model.isPriceOld ? .secondary : .primary)
            } else {
                Text(verbatim: TradeText.missingValue)
                    .accessibilityLabel(Text(TradeText.noPrice))
            }
        } label: {
            Text(TradeText.btcPrice)
        }
        .font(.title2)
    }

    private var status: some View {
        HStack(spacing: Spacing.l) {
            statusLabel(model.connection.label, symbol: model.connection.symbolName)
            if model.isPriceOld {
                statusLabel(TradeText.oldPrice, symbol: AppSymbol.oldPrice)
            }
            Spacer()
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
    }

    private var amountInput: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Picker(selection: $model.side) {
                ForEach([TradeSide.buy, .sell], id: \.self) { side in
                    Text(side.title)
                }
            } label: {
                Text(TradeText.side)
            }
            .pickerStyle(.segmented)
            TextField(text: $model.amountText) {
                Text(model.side.amountLabel)
            }
            .keyboardType(.decimalPad)
            .textFieldStyle(.roundedBorder)
            if let error = model.amountError {
                statusLabel(error.message, symbol: AppSymbol.invalidInput)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    var body: some View {
        ScreenContainer(
            state: model.viewState,
            reload: {
                await model.onAction(.load)
            },
            content: balances
        )
        .scrollDismissesKeyboard(.immediately)
        .task {
            await model.onAction(.load)
        }
        .task {
            await model.onAction(.watchPrice)
        }
        .task {
            await model.onAction(.watchConnection)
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
            status
            Divider()
            balanceRow(TradeText.usdBalance, DisplayFormat.usd(wallet.usdBalance.amount))
            balanceRow(TradeText.btcBalance, DisplayFormat.btc(wallet.btcBalance.amount))
            balanceRow(
                TradeText.portfolioValue,
                model.portfolioValue.map { DisplayFormat.usd($0.amount) } ?? TradeText.missingValue
            )
            Divider()
            amountInput
        }
    }

    private func balanceRow(_ title: LocalizedStringResource, _ value: String) -> some View {
        LabeledContent {
            Text(verbatim: value)
        } label: {
            Text(title)
        }
    }

    private func statusLabel(_ title: LocalizedStringResource, symbol: String) -> some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: symbol)
        }
    }
}
