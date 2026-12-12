import SwiftUI

enum Radius {
    static let control: CGFloat = 8
    static let card: CGFloat = 12
}

enum Stroke {
    static let normal: CGFloat = 1
    static let focused: CGFloat = 2
}

extension View {
    func card() -> some View {
        padding(Spacing.xl)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.cardBackground), in: .rect(cornerRadius: Radius.card))
    }
}
