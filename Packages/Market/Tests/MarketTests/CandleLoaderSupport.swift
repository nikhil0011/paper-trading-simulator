import Foundation
import Model
import os

@testable import Market

/// A reply with one candle per minute. The last one is the forming candle.
func klineBody(_ minutes: Range<Int>, high: String = "110", close: String = "100") -> String {
    let rows = minutes.map { minute in
        let open = minute * 60_000
        return """
            [\(open),"100","\(high)","90","\(close)","1",\(open + 59_999),"0",1,"0","0","0"]
            """
    }
    return "[\(rows.joined(separator: ","))]"
}

struct SteppingTime: TimeProvider {
    private let current = OSAllocatedUnfairLock(initialState: ContinuousClock.now)

    var now: ContinuousClock.Instant {
        current.withLock { $0 }
    }

    func advance(by duration: Duration) {
        current.withLock { $0 = $0.advanced(by: duration) }
    }
}

func updates(
    _ loader: CandleLoader,
    _ policy: FetchPolicy,
    interval: CandleInterval = .oneMinute
) async -> [CandleUpdate] {
    var all: [CandleUpdate] = []
    for await update in await loader.updates(for: .btcUSD, interval: interval, policy: policy) {
        all.append(update)
    }
    return all
}
