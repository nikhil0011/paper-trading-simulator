import SwiftUI

// Fixed sizes that still grow with the text size set on the phone.
extension Font {
    static let appPrice = Font.custom("Montserrat-SemiBold", size: 34, relativeTo: .largeTitle)
    static let appAmount = Font.custom("Montserrat-Medium", size: 24, relativeTo: .title2)
    static let appBody = Font.custom("Montserrat-Regular", size: 16, relativeTo: .body)
    static let appBodyStrong = Font.custom("Montserrat-SemiBold", size: 16, relativeTo: .headline)
    static let appButton = Font.custom("Montserrat-Medium", size: 16, relativeTo: .body)
    static let appCaption = Font.custom("Montserrat-Regular", size: 14, relativeTo: .subheadline)
}
