import Foundation

enum AmountError: Error {
    case notANumber
    case tooManyDecimalPlaces
}

// Stricter than Foundation's parsers, which read "12abc" as 12 and, in English, "1,5" as 15.
enum AmountParser {
    static func amount(
        from text: String,
        decimalPlaces: Int,
        locale: Locale
    ) throws(AmountError) -> Decimal? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else {
            return nil
        }
        let parts = trimmed.components(separatedBy: locale.decimalSeparator ?? ".")
        guard parts.count <= 2 else {
            throw .notANumber
        }
        let whole = try wholeDigits(parts[0], separator: locale.groupingSeparator ?? ",")
        let fraction = try digits(parts.count == 2 ? parts[1] : "")
        guard
            !(whole + fraction).isEmpty,
            let amount = Decimal(string: "0\(whole).\(fraction)0")
        else {
            throw .notANumber
        }
        guard fraction.count <= decimalPlaces else {
            throw .tooManyDecimalPlaces
        }
        return amount
    }
}

extension AmountParser {
    // The last group has three digits. Some regions use two for the middle ones.
    private static func wholeDigits(
        _ text: String,
        separator: String
    ) throws(AmountError) -> String {
        let groups = text.components(separatedBy: separator)
        if groups.count > 1 {
            guard
                (1...3).contains(groups[0].count),
                groups.dropFirst().dropLast().allSatisfy({ (2...3).contains($0.count) }),
                groups[groups.count - 1].count == 3
            else {
                throw .notANumber
            }
        }
        return try digits(groups.joined())
    }

    // Turns the digits of any script, such as Arabic ones, into 0 to 9.
    private static func digits(_ text: String) throws(AmountError) -> String {
        var result = ""
        for character in text {
            guard
                character.unicodeScalars.first?.properties.generalCategory == .decimalNumber,
                let value = character.wholeNumberValue
            else {
                throw .notANumber
            }
            result += String(value)
        }
        return result
    }
}
