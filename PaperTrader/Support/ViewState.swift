import Foundation

enum ViewState<Value: Equatable>: Equatable {
    case loading
    case success(Value)
    case empty(EmptyContent)
    case error(LocalizedStringResource)
}

struct EmptyContent: Equatable {
    let title: LocalizedStringResource
    var message: LocalizedStringResource?
    var systemImage = AppSymbol.empty
    var actionTitle: LocalizedStringResource?
}
