import Foundation
import Model

public actor PriceFeed {
    public nonisolated let messages: AsyncStream<Data>
    public nonisolated let states: AsyncStream<ConnectionState>
    private(set) var state = ConnectionState.connecting
    private var socket: (any PriceSocket)?
    private var running: Task<Void, Never>?
    private let output: AsyncStream<Data>.Continuation
    private let stateOutput: AsyncStream<ConnectionState>.Continuation
    private let makeSocket: @Sendable () async -> any PriceSocket
    private let backoff: Backoff
    private let pauseBeforeRetry: @Sendable (Duration) async throws -> Void
    private let logger = makeLogger(category: "Market")

    init(
        makeSocket: @escaping @Sendable () async -> any PriceSocket,
        backoff: Backoff,
        pauseBeforeRetry: @escaping @Sendable (Duration) async throws -> Void = {
            try await Task.sleep(for: $0)
        }
    ) {
        self.makeSocket = makeSocket
        self.backoff = backoff
        self.pauseBeforeRetry = pauseBeforeRetry
        (messages, output) = AsyncStream.makeStream(of: Data.self)
        (states, stateOutput) = AsyncStream.makeStream(of: ConnectionState.self)
    }

    public init(makeSocket: @escaping @Sendable () async -> any PriceSocket) {
        self.init(makeSocket: makeSocket, backoff: .standard)
    }

    public func start() {
        guard running == nil else {
            return
        }
        running = Task {
            await run()
        }
    }

    public func stop() async {
        let loop = running
        running = nil
        loop?.cancel()
        await closeSocket()
        await loop?.value
    }

    private func run() async {
        setState(.connecting)
        var failures = 0
        while !Task.isCancelled {
            await connectAndRead { failures = 0 }
            await closeSocket()
            guard !Task.isCancelled else {
                return
            }
            setState(.reconnecting(attempt: failures + 1))
            do {
                try await pauseBeforeRetry(backoff.delay(forFailures: failures))
            } catch {
                return
            }
            failures += 1
        }
    }

    private func connectAndRead(onMessage: () -> Void) async {
        let connection = await makeSocket()
        socket = connection
        do {
            try await connection.connect()
            setState(.connected)
            for try await message in connection.messages() {
                onMessage()
                output.yield(message)
            }
        } catch {
            logger.debug("socket ended: \(String(describing: error), privacy: .public)")
        }
    }

    private func closeSocket() async {
        guard let open = socket else {
            return
        }
        socket = nil
        await open.close()
    }

    private func setState(_ new: ConnectionState) {
        state = new
        stateOutput.yield(new)
    }
}
