import Foundation
import Market

extension ConnectionState {
    var label: LocalizedStringResource {
        switch self {
        case .connecting: TradeText.connecting
        case .connected: TradeText.connected
        case .reconnecting: TradeText.reconnecting
        case .failed: TradeText.disconnected
        }
    }

    var symbolName: String {
        switch self {
        case .connecting: AppSymbol.connecting
        case .connected: AppSymbol.connected
        case .reconnecting: AppSymbol.connecting
        case .failed: AppSymbol.disconnected
        }
    }
}
