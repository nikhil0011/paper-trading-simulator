#if DEBUG
    import Foundation
    import Model

    extension Candle {
        static var preview: [Candle] {
            let start = Date(timeIntervalSince1970: 1_800_000_000)
            var close: Decimal = 48_000
            return (0..<30).map { index in
                let open = close
                close += Decimal((index * 37) % 11 - 5) * 4
                return Candle(
                    openTime: start.addingTimeInterval(TimeInterval(index) * 60),
                    open: open,
                    high: max(open, close) + 8,
                    low: min(open, close) - 8,
                    close: close,
                    volume: 1,
                    isForming: index == 29
                )
            }
        }
    }
#endif
