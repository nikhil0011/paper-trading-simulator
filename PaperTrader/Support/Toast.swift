import SwiftUI

struct Toast: View {
    let message: LocalizedStringResource

    var body: some View {
        Label {
            Text(message)
        } icon: {
            Image(systemName: AppSymbol.success)
        }
        .font(.appCaption)
        .foregroundStyle(Color(.up))
        .frame(maxWidth: .infinity)
        .padding(.horizontal, Spacing.xl)
        .padding(.vertical, Spacing.l)
        .background(Color(.upSoft), in: .rect(cornerRadius: Radius.control))
    }
}

#Preview {
    Toast(message: TradeText.bought)
        .padding(Spacing.xxl)
}
