import Model
import SwiftUI

struct SidePicker: View {
    @Binding var side: TradeSide

    var body: some View {
        Picker(selection: $side) {
            ForEach([TradeSide.buy, .sell], id: \.self) { side in
                Text(side.title)
            }
        } label: {
            Text(TradeText.side)
        }
        .pickerStyle(.segmented)
    }
}

#Preview {
    @Previewable @State var side = TradeSide.buy
    SidePicker(side: $side)
        .padding(Spacing.xl)
}
