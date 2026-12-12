import Foundation
import Testing

@testable import PaperTrader

private func minute(_ number: Int) -> Date {
    Date(timeIntervalSince1970: TimeInterval(number) * 60)
}

private func window(newest: Int) -> ChartWindow {
    var window = ChartWindow(interval: .oneMinute)
    window.update(newest: minute(newest))
    return window
}

struct ChartWindowTests {
    @Test func theNewestCandleIsAtTheRightEdge() {
        let window = window(newest: 499)

        #expect(window.start == minute(440))
        #expect(window.isAtLatest)
    }

    @Test func aNewCandleMovesAChartThatShowsTheLatest() {
        var window = window(newest: 499)

        window.update(newest: minute(500))

        #expect(window.start == minute(441))
    }

    @Test func aNewCandleDoesNotMoveAScrolledChart() {
        var window = window(newest: 499)
        window.start = minute(100)

        window.update(newest: minute(500))

        #expect(window.start == minute(100))
        #expect(!window.isAtLatest)
    }

    @Test(arguments: [(1, 20), (40, 40), (1_000, 500)])
    func zoomStopsAtTheLimits(asked: Int, shown: Int) {
        var window = window(newest: 499)

        window.zoom(to: asked)

        #expect(window.count == shown)
        #expect(window.isAtLatest)
    }

    @Test func zoomingAScrolledChartKeepsItsRightEdge() {
        var window = window(newest: 499)
        window.start = minute(100)

        window.zoom(to: 30)

        #expect(window.start == minute(130))
    }

    @Test func theLatestCandleCanBeShownAgain() {
        var window = window(newest: 499)
        window.start = minute(100)

        window.showLatest()

        #expect(window.isAtLatest)
    }

    @Test(arguments: [(60, 1), (100, 1), (101, 2), (500, 5)])
    func candlesAreMergedWhenTooManyWouldBeDrawn(count: Int, groupSize: Int) {
        var window = window(newest: 499)

        window.zoom(to: count)

        #expect(window.groupSize == groupSize)
    }
    @Test func aMergedChartLeavesRoomForTheNewestBody() {
        var window = window(newest: 499)

        window.zoom(to: 500)

        // Five minutes to a body, so two and a half minutes of room after it.
        #expect(window.start == minute(499).addingTimeInterval(150 - 500 * 60))
    }
}
