import Model
import SwiftUI

struct AmountField: View {
    let side: TradeSide
    @Binding var text: String
    let isFocused: FocusState<Bool>.Binding

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text(side.amountLabel)
                .font(.appCaption)
                .foregroundStyle(Color(.textSecondary))
                .accessibilityHidden(true)
            HStack(spacing: Spacing.m) {
                TextField(text: $text) {
                    Text(verbatim: DisplayFormat.zero(side.amountCurrency))
                        .foregroundStyle(Color(.placeholder))
                }
                .font(.appAmount)
                .monospacedDigit()
                .keyboardType(.decimalPad)
                .focused(isFocused)
                .accessibilityLabel(Text(side.amountLabel))
                Text(verbatim: side.amountCurrency.code)
                    .font(.appBodyStrong)
                    .foregroundStyle(Color(.textSecondary))
            }
            .padding(Spacing.l)
            .overlay {
                RoundedRectangle(cornerRadius: Radius.control)
                    .strokeBorder(
                        isFocused.wrappedValue ? Color.primary : Color(.border),
                        lineWidth: isFocused.wrappedValue ? Stroke.focused : Stroke.normal
                    )
            }
        }
    }
}

#Preview {
    @Previewable @State var text = ""
    @Previewable @FocusState var isFocused: Bool
    AmountField(side: .buy, text: $text, isFocused: $isFocused)
        .padding(Spacing.xl)
}
