import Foundation
import Model

// The part of the history the chart shows.
struct ChartWindow: Equatable {
    static let countLimits = 20...500
    // More bodies than this are too thin to read, so neighbours are merged.
    static let drawnLimit = 100

    var start = Date.distantPast
    private(set) var count = 60
    private(set) var newest: Date?
    let interval: CandleInterval

    var groupSize: Int {
        (count + Self.drawnLimit - 1) / Self.drawnLimit
    }
    var drawnSeconds: TimeInterval {
        Double(groupSize) * interval.seconds
    }
    var length: TimeInterval {
        Double(count) * interval.seconds
    }
    var isAtLatest: Bool {
        start >= latestStart.addingTimeInterval(-interval.seconds)
    }
    private var latestStart: Date {
        // A merged body is wider than one interval and needs the room to show whole.
        let margin = max(interval.seconds, drawnSeconds / 2)
        return (newest ?? .distantPast).addingTimeInterval(margin - length)
    }

    init(interval: CandleInterval) {
        self.interval = interval
    }

    // A chart that shows the newest candle keeps showing it; a scrolled one stays put.
    mutating func update(newest date: Date) {
        let follows = newest == nil || isAtLatest
        newest = date
        if follows {
            showLatest()
        }
    }

    mutating func zoom(to newCount: Int) {
        let follows = isAtLatest
        let end = start.addingTimeInterval(length)
        count = min(max(newCount, Self.countLimits.lowerBound), Self.countLimits.upperBound)
        if follows {
            showLatest()
        } else {
            start = end.addingTimeInterval(-length)
        }
    }

    mutating func showLatest() {
        start = latestStart
    }

    func visible(_ candles: [Candle]) -> [Candle] {
        between(candles, from: start, to: start.addingTimeInterval(length))
    }

    // One window either side, so a scroll has candles to move to without drawing all of them.
    func nearby(_ candles: [Candle]) -> [Candle] {
        between(
            candles,
            from: start.addingTimeInterval(-length),
            to: start.addingTimeInterval(2 * length)
        )
    }
}

extension ChartWindow {
    private func between(_ candles: [Candle], from: Date, to: Date) -> [Candle] {
        candles.filter { $0.openTime >= from && $0.openTime <= to }
    }
}
