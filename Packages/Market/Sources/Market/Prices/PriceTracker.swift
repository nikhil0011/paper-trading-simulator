import Foundation
import Model

actor PriceTracker {
    nonisolated let freshness: AsyncStream<Freshness>
    private(set) var latest: PriceSnapshot?
    private(set) var droppedCount = 0
    private var validator = PriceValidator()
    private var published = Freshness.stale
    private var watcher: Task<Void, Never>?
    private let output: AsyncStream<Freshness>.Continuation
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
        (freshness, output) = AsyncStream.makeStream(of: Freshness.self)
    }

    func receive(_ message: PriceFeed.ReceivedMessage) {
        do {
            let tick = try validator.validate(message.data, receivedAt: message.receivedAt)
            latest = PriceSnapshot(price: tick.price, receivedAt: tick.receivedAt)
            publish(isStale ? .stale : .fresh)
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
        publish(.stale)
    }

    private func publish(_ new: Freshness) {
        guard published != new else {
            return
        }
        published = new
        output.yield(new)
    }

    enum Freshness: Equatable, Sendable {
        case fresh
        case stale
    }
}
