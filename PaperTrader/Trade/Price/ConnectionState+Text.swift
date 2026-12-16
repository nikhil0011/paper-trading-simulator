import Foundation
import Market

extension ConnectionState {
    var label: LocalizedStringResource {
        switch self {
        case .connecting: .tradeConnecting
        case .connected: .tradeConnected
        case .reconnecting: .tradeReconnecting
        case .failed: .tradeDisconnected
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
