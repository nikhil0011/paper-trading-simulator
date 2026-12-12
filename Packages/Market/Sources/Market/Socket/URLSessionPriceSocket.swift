import Foundation

public struct URLSessionPriceSocket: PriceSocket {
    private let task: URLSessionWebSocketTask

    public init(url: URL, session: URLSession = .shared) {
        task = session.webSocketTask(with: url)
    }

    // Not a ping: one sent right after resume often gets no reply, and the wait never ends.
    public func connect() async throws(PriceSocketError) {
        let opening = SocketOpening()
        task.delegate = opening
        task.resume()
        guard await opening.isOpen() else {
            throw .connectionFailed
        }
    }

    public func messages() -> AsyncThrowingStream<Data, any Error> {
        let (stream, continuation) = AsyncThrowingStream.makeStream(of: Data.self)
        let reader = Task {
            do {
                while true {
                    switch try await task.receive() {
                    case .data(let data):
                        continuation.yield(data)
                    case .string(let string):
                        continuation.yield(Data(string.utf8))
                    @unknown default:
                        break
                    }
                }
            } catch {
                continuation.finish(throwing: PriceSocketError.closed)
            }
        }
        continuation.onTermination = { _ in
            reader.cancel()
        }
        return stream
    }

    public func close() {
        task.cancel(with: .goingAway, reason: nil)
    }
}
