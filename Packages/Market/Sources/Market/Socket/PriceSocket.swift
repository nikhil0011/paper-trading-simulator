import Foundation

public protocol PriceSocket: Sendable {
    func connect() async throws(PriceSocketError)
    func messages() -> AsyncThrowingStream<Data, any Error>
    func close() async
}

public enum PriceSocketError: Error, Equatable, Sendable {
    case connectionFailed
    case closed
}
