import Foundation
import Model

actor PriceTracker {
    nonisolated let states: AsyncStream<State>
    private(set) var latest: PriceSnapshot?
    private(set) var droppedCount = 0
    private var validator = PriceValidator()
    private var published = State.noPrice
    private var watcher: Task<Void, Never>?
    private let output: AsyncStream<State>.Continuation
    private let time: any TimeProvider
    private let rule: StalePriceRule
    private let pause: @Sendable (Duration) async throws -> Void

    var isStale: Bool {
        guard let latest else {
            return true
        }
        return rule.isStale(latest)
    }

    init(
        time: any TimeProvider = ContinuousTimeProvider(),
        pause: @escaping @Sendable (Duration) async throws -> Void = {
            try await Task.sleep(for: $0)
        }
    ) {
        self.time = time
        self.pause = pause
        rule = StalePriceRule(time: time)
        // Each state is complete, so a slow listener only needs the newest.
        (states, output) = AsyncStream.makeStream(
            of: State.self,
            bufferingPolicy: .bufferingNewest(1)
        )
        output.yield(published)
    }

    func receive(_ message: PriceFeed.ReceivedMessage) {
        do {
            let tick = try validator.validate(message.data, receivedAt: message.receivedAt)
            let snapshot = PriceSnapshot(price: tick.price, receivedAt: tick.receivedAt)
            latest = snapshot
            publish(rule.isStale(snapshot) ? .stale(snapshot) : .fresh(snapshot))
            startWatching()
        } catch {
            droppedCount += 1
        }
    }

    func follow(_ messages: AsyncStream<PriceFeed.ReceivedMessage>) async {
        for await message in messages {
            receive(message)
        }
    }

    private func startWatching() {
        guard watcher == nil else {
            return
        }
        watcher = Task {
            await watch()
        }
    }

    // One timer for the whole stream: a newer price only makes it sleep again.
    private func watch() async {
        defer {
            watcher = nil
        }
        while let latest, !rule.isStale(latest) {
            do {
                // The extra millisecond passes the limit, which is itself still fresh.
                try await pause(rule.timeLeft(for: latest) + .milliseconds(1))
            } catch {
                return
            }
        }
        if let latest {
            publish(.stale(latest))
        }
    }

    private func publish(_ new: State) {
        guard published != new else {
            return
        }
        published = new
        output.yield(new)
    }

    enum State: Equatable, Sendable {
        case noPrice
        case fresh(PriceSnapshot)
        case stale(PriceSnapshot)
    }
}
