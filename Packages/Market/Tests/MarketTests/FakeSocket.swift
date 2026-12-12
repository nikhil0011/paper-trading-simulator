import Foundation

@testable import Market

/// Plays a connection from the test: `send` pushes a message, `drop` ends it with an error.
actor FakeSocket: PriceSocket {
    nonisolated let stream: AsyncThrowingStream<Data, any Error>
    private(set) var connectCount = 0
    private(set) var closeCount = 0
    private let continuation: AsyncThrowingStream<Data, any Error>.Continuation
    private let connects: Bool

    init(connects: Bool = true) {
        self.connects = connects
        (stream, continuation) = AsyncThrowingStream.makeStream(of: Data.self)
    }

    func connect() async throws(PriceSocketError) {
        connectCount += 1
        guard connects else {
            throw .connectionFailed
        }
    }

    nonisolated func messages() -> AsyncThrowingStream<Data, any Error> {
        stream
    }

    func close() async {
        closeCount += 1
        continuation.finish()
    }

    func send(_ text: String) {
        continuation.yield(Data(text.utf8))
    }

    func drop() {
        continuation.finish(throwing: PriceSocketError.closed)
    }
}

/// Hands out one socket per connection and remembers how many were asked for.
actor SocketSource {
    private(set) var madeCount = 0
    private var sockets: [FakeSocket]

    init(_ sockets: [FakeSocket]) {
        self.sockets = sockets
    }

    func next() -> FakeSocket {
        madeCount += 1
        return sockets.removeFirst()
    }
}
