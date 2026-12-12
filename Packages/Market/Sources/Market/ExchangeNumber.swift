import Foundation

/// The exchange sends amounts as text: plain digits with a dot, whatever the phone's region.
enum ExchangeNumber {
    private static let locale = Locale(identifier: "en_US_POSIX")

    static func decimal(from text: String) -> Decimal? {
        guard text.wholeMatch(of: /[0-9]+(\.[0-9]+)?/) != nil else {
            return nil
        }
        return Decimal(string: text, locale: locale)
    }
}
