import Foundation

public struct URLSessionPriceSocket: PriceSocket {
    private let task: URLSessionWebSocketTask

    public init(url: URL, session: URLSession = .shared) {
        task = session.webSocketTask(with: url)
    }

    // A ping answered by the server is the only sign the handshake worked.
    public func connect() async throws(PriceSocketError) {
        task.resume()
        let answered = await Self.isAnswered { reply in
            task.sendPing(pongReceiveHandler: reply)
        }
        guard answered else {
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

    // Not a continuation: iOS can call the reply twice, and resuming twice crashes.
    static func isAnswered(
        _ ping: (@escaping @Sendable ((any Error)?) -> Void) -> Void
    ) async -> Bool {
        let (replies, output) = AsyncStream.makeStream(of: Bool.self)
        ping { error in
            output.yield(error == nil)
            output.finish()
        }
        var iterator = replies.makeAsyncIterator()
        return await iterator.next() == true
    }
}
