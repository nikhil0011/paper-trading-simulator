import Foundation
import Market

extension PriceState {
    var shownPrice: Decimal? {
        switch self {
        case .noPrice: nil
        case .fresh(let snapshot), .stale(let snapshot): snapshot.price
        }
    }

    var isOld: Bool {
        if case .stale = self {
            true
        } else {
            false
        }
    }
}
