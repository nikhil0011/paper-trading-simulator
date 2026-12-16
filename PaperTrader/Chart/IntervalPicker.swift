import Model
import SwiftUI

struct IntervalPicker: View {
    let selected: CandleInterval
    let select: (CandleInterval) -> Void

    var body: some View {
        Picker(selection: Binding(get: { selected }, set: select)) {
            ForEach(CandleInterval.allCases, id: \.self) { interval in
                Text(interval.title)
                    .accessibilityLabel(Text(interval.spokenTitle))
            }
        } label: {
            Text(ChartText.interval)
        }
        .pickerStyle(.segmented)
    }
}

#if DEBUG
    #Preview {
        IntervalPicker(selected: .standard) { _ in }
            .padding(Spacing.xl)
    }
#endif
