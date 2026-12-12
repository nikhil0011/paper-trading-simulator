import Model
import SwiftUI

struct OrderForm: View {
    @Bindable var model: TradeViewModel
    @FocusState private var isAmountFocused: Bool

    var body: some View {
        VStack(spacing: Spacing.xl) {
            SidePicker(side: $model.draft.side)
                .disabled(model.isSubmitting)
            AmountField(
                side: model.draft.side,
                text: $model.draft.amountText,
                isFocused: $isAmountFocused
            )
            .disabled(model.isSubmitting)
            LoadingButton(model.draft.side.submitTitle, isLoading: model.isSubmitting) {
                isAmountFocused = false
                await model.onAction(.submit)
            }
            .disabled(!model.isSubmitting && model.blockedReason != nil)
            if let message = model.tradeFailure ?? model.blockedReason?.message {
                Text(message)
                    .font(.appCaption)
                    .foregroundStyle(Color(.textSecondary))
                    .multilineTextAlignment(.center)
            }
        }
        .card()
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button {
                    isAmountFocused = false
                } label: {
                    Text(CommonText.done)
                }
            }
        }
    }
}

#if DEBUG
    #Preview("Empty") {
        TradePreview { model in
            OrderForm(model: model)
                .padding(Spacing.xl)
                .background(Color(.screenBackground))
        }
    }

    #Preview("Ready") {
        TradePreview(amount: "100") { model in
            OrderForm(model: model)
                .padding(Spacing.xl)
                .background(Color(.screenBackground))
        }
    }

    #Preview("Not enough dollars") {
        TradePreview(amount: "20000") { model in
            OrderForm(model: model)
                .padding(Spacing.xl)
                .background(Color(.screenBackground))
        }
    }

    #Preview("Refused") {
        TradePreview(amount: "100", refusal: .stalePrice) { model in
            OrderForm(model: model)
                .padding(Spacing.xl)
                .background(Color(.screenBackground))
        }
    }
#endif
