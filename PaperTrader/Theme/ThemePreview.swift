#if DEBUG
    import SwiftUI

    struct ThemePreview: View {
        var body: some View {
            VStack(alignment: .leading, spacing: Spacing.xl) {
                swatch("up", Color(.up), on: Color(.upSoft))
                swatch("down", Color(.down), on: Color(.downSoft))
                swatch("selectionRule", Color(.selectionRule), on: .clear)
            }
            .padding(Spacing.xxl)
        }
    }

    extension ThemePreview {
        fileprivate func swatch(_ name: String, _ color: Color, on tint: Color) -> some View {
            HStack(spacing: Spacing.l) {
                color.frame(width: Spacing.huge, height: Spacing.huge)
                Text(verbatim: name)
                    .font(.subheadline)
                    .foregroundStyle(color)
                    .padding(Spacing.m)
                    .background(tint)
            }
        }
    }

    #Preview("Light") {
        ThemePreview().preferredColorScheme(.light)
    }

    #Preview("Dark") {
        ThemePreview().preferredColorScheme(.dark)
    }
#endif
