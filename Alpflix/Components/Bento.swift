import SwiftUI

// 2.0 tasarımı (Android 7.0 ile aynı): her şeyi bir arada toplayan pano kutuları, cam inceliği,
// sinematik sadelik. iOS 26'da cam düğmeler sistemin Liquid Glass'ı; önceki sürümlerde ince malzeme.

/// Cam kenarı: üstte parlak, aşağı doğru sönen ince çizgi.
struct GlassBorder: View {
    var radius: CGFloat = Theme.tileRadius

    var body: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .strokeBorder(
                LinearGradient(colors: [Color.white.opacity(0.12), Color.white.opacity(0.07), Color.white.opacity(0.06)],
                               startPoint: .top, endPoint: .bottom),
                lineWidth: 0.75
            )
    }
}

/// Pano kutusu (4.0, Alptrack'teki gibi): düz yüzey, ince kenar, ölçülü köşe; [accent] kutunun kenarı ve etiketi turuncu.
struct BentoTile<Content: View>: View {
    var accent = false
    var padding: CGFloat = 16
    private let content: Content

    init(accent: Bool = false, padding: CGFloat = 16, @ViewBuilder content: () -> Content) {
        self.accent = accent
        self.padding = padding
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.s(8)) { content }
            .padding(Theme.s(padding))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous)
                    .strokeBorder(accent ? Theme.accent.opacity(0.45) : Theme.border, lineWidth: 1)
            )
            .foregroundStyle(Theme.text)
            .contentShape(RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous))
            .contentShape(.hoverEffect, RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous))
            .hoverEffect(.lift)
    }
}

/// Kutunun üst etiketi.
struct TileLabel: View {
    let text: String
    var accent = false

    var body: some View {
        Text(text)
            .font(Theme.body(12).weight(.medium))
            .foregroundStyle(accent ? Theme.accent : Theme.textSecondary)
            .lineLimit(1)
            .accessibilityAddTraits(.isHeader)
    }
}

extension View {
    /// Görselin üstünde duran cam hap (düğmeler).
    @ViewBuilder
    func glassCapsule() -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular.interactive(), in: Capsule())
        } else {
            self.background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(Theme.text.opacity(0.16), lineWidth: 0.75))
        }
    }
}
