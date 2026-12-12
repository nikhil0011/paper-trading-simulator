import Foundation

/// Waits for iOS to say whether the socket opened.
final class SocketOpening: NSObject, Sendable {
    private let replies: AsyncStream<Bool>
    private let output: AsyncStream<Bool>.Continuation

    override init() {
        (replies, output) = AsyncStream.makeStream(of: Bool.self)
    }

    func isOpen() async -> Bool {
        var iterator = replies.makeAsyncIterator()
        return await iterator.next() == true
    }
}

extension SocketOpening: URLSessionWebSocketDelegate {
    func urlSession(
        _ session: URLSession,
        webSocketTask: URLSessionWebSocketTask,
        didOpenWithProtocol protocol: String?
    ) {
        report(true)
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didCompleteWithError error: (any Error)?
    ) {
        report(false)
    }
}

extension SocketOpening {
    // Only the first report counts: the stream ignores anything after it has finished.
    private func report(_ isOpen: Bool) {
        output.yield(isOpen)
        output.finish()
    }
}
