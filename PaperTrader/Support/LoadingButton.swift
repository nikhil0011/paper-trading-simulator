import SwiftUI

struct LoadingButton: View {
    @Environment(\.isEnabled) private var isEnabled
    private let title: LocalizedStringResource
    private let isLoading: Bool
    private let action: () async -> Void

    var body: some View {
        Button {
            guard !isLoading else {
                return
            }
            Task {
                await action()
            }
        } label: {
            if isLoading {
                ProgressView()
                    .tint(Color(.cardBackground))
            } else {
                Text(title)
                    .font(.appButton)
                    .foregroundStyle(Color(isEnabled ? .cardBackground : .textSecondary))
                    .frame(maxWidth: .infinity)
            }
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(isLoading ? .circle : .roundedRectangle(radius: Radius.control))
        .tint(Color(.buttonPrimary))
        .controlSize(.large)
        .allowsHitTesting(!isLoading)
        .animation(.default, value: isLoading)
        .accessibilityLabel(Text(title))
        .accessibilityValue(isLoading ? Text(CommonText.loading) : Text(verbatim: ""))
    }

    init(
        _ title: LocalizedStringResource,
        isLoading: Bool,
        action: @escaping () async -> Void
    ) {
        self.title = title
        self.isLoading = isLoading
        self.action = action
    }
}

#Preview {
    VStack(spacing: Spacing.xl) {
        LoadingButton("Buy", isLoading: false) {}
        LoadingButton("Buy", isLoading: true) {}
        LoadingButton("Sell", isLoading: false) {}
            .disabled(true)
    }
    .padding(Spacing.xl)
}
