import SwiftUI

struct ScreenContainer<Value: Equatable, Content: View>: View {
    private let state: ViewState<Value>
    private let reload: () async -> Void
    private let emptyAction: () async -> Void
    private let content: (Value) -> Content

    var body: some View {
        ScrollView {
            switch state {
            case .success(let value):
                content(value)
                    .padding(Spacing.xl)
            case .loading:
                ProgressView()
                    .accessibilityLabel(Text(CommonText.loading))
                    .containerRelativeFrame(.vertical)
            case .empty(let empty):
                emptyView(empty)
                    .containerRelativeFrame(.vertical)
            case .error(let message):
                errorView(message)
                    .containerRelativeFrame(.vertical)
            }
        }
        .refreshable {
            await reload()
        }
    }

    init(
        state: ViewState<Value>,
        reload: @escaping () async -> Void,
        emptyAction: @escaping () async -> Void = {},
        @ViewBuilder content: @escaping (Value) -> Content
    ) {
        self.state = state
        self.reload = reload
        self.emptyAction = emptyAction
        self.content = content
    }
}

extension ScreenContainer {
    private func emptyView(_ empty: EmptyContent) -> some View {
        ContentUnavailableView {
            Label {
                Text(empty.title)
            } icon: {
                Image(systemName: empty.systemImage)
            }
        } description: {
            if let message = empty.message {
                Text(message)
            }
        } actions: {
            if let actionTitle = empty.actionTitle {
                button(actionTitle, action: emptyAction)
            }
        }
    }

    private func errorView(_ message: LocalizedStringResource) -> some View {
        ContentUnavailableView {
            Label {
                Text(message)
            } icon: {
                Image(systemName: AppSymbol.retry)
            }
        } actions: {
            button(CommonText.tryAgain, action: reload)
        }
    }

    private func button(
        _ title: LocalizedStringResource,
        action: @escaping () async -> Void
    ) -> some View {
        Button {
            Task {
                await action()
            }
        } label: {
            Text(title)
        }
    }
}
