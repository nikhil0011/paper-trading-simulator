import Foundation

@testable import Market

/// Plays a connection from the test: `send` pushes a message, `drop` ends it with an error.
actor FakeSocket: PriceSocket {
    nonisolated let stream: AsyncThrowingStream<Data, any Error>
    nonisolated let canConnect: Bool
    nonisolated let closes: AsyncStream<Void>
    private(set) var connectCount = 0
    private(set) var closeCount = 0
    private let continuation: AsyncThrowingStream<Data, any Error>.Continuation
    private let closeOutput: AsyncStream<Void>.Continuation
    private let connects: Bool
    private let isHeld: Bool
    private let opened: AsyncStream<Void>
    private let openOutput: AsyncStream<Void>.Continuation

    init(connects: Bool = true, held: Bool = false) {
        self.connects = connects
        canConnect = connects
        isHeld = held
        (opened, openOutput) = AsyncStream.makeStream(of: Void.self)
        (stream, continuation) = AsyncThrowingStream.makeStream(of: Data.self)
        (closes, closeOutput) = AsyncStream.makeStream(of: Void.self)
    }

    func connect() async throws(PriceSocketError) {
        connectCount += 1
        if isHeld {
            for await _ in opened {
                break
            }
        }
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
        closeOutput.yield()
    }

    /// Lets a held `connect` finish.
    func open() {
        openOutput.yield()
    }

    func closed() async {
        for await _ in closes {
            return
        }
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

/// Stays inside `connect` until released, like a slow handshake.
actor SlowSocket: PriceSocket {
    nonisolated let connecting: AsyncStream<Void>
    nonisolated let closing: AsyncStream<Void>
    private let connectingOutput: AsyncStream<Void>.Continuation
    private let closingOutput: AsyncStream<Void>.Continuation
    private var held: CheckedContinuation<Void, Never>?

    init() {
        (connecting, connectingOutput) = AsyncStream.makeStream(of: Void.self)
        (closing, closingOutput) = AsyncStream.makeStream(of: Void.self)
    }

    func connect() async throws(PriceSocketError) {
        await withCheckedContinuation {
            held = $0
            connectingOutput.yield()
        }
    }

    nonisolated func messages() -> AsyncThrowingStream<Data, any Error> {
        AsyncThrowingStream { $0.finish() }
    }

    func close() async {
        closingOutput.yield()
    }

    func release() {
        held?.resume()
        held = nil
    }
}

extension AsyncStream<SocketFeed.Event>.Iterator {
    mutating func nextMessage() async -> String? {
        while let event = await next() {
            if case .message(let message) = event {
                return String(data: message.data, encoding: .utf8)
            }
        }
        return nil
    }

    mutating func nextState() async -> ConnectionState? {
        while let event = await next() {
            if case .state(let state) = event {
                return state
            }
        }
        return nil
    }
}
