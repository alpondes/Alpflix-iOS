import SwiftUI

// 3.28 tasarımı (kullanıcı kararı: "Cam Katmanlar"): koyu zeminde yumuşak renk ışıkları, üstünde cam kartlar ve cam düğmeler.
// iOS 26'da sistemin Liquid Glass'ı, öncesinde ince malzeme + ince ışık kenarı.

/// Ortam zemini: neredeyse siyah zemin, solda mavi-gri, sağda sıcak bir ışık (sabit, animasyonsuz).
/// [tint] verilirse (ör. izlenen dizinin rengi) üstteki ışık o renkte.
struct AmbientBackground: View {
    var tint: Color? = nil

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            ZStack(alignment: .topLeading) {
                Theme.background
                Circle()
                    .fill(tint ?? Theme.ambientCool)
                    .frame(width: max(520, w * 0.9), height: max(520, w * 0.9))
                    .offset(x: -w * 0.18, y: -160)
                    .blur(radius: 90)
                    .opacity(0.55)
                Circle()
                    .fill(Theme.ambientWarm)
                    .frame(width: max(360, w * 0.6), height: max(360, w * 0.6))
                    .offset(x: w * 0.62, y: 300)
                    .blur(radius: 100)
                    .opacity(0.42)
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
            .clipped()
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension View {
    /// Cam kart: iOS 26'da Liquid Glass, öncesinde ince malzeme, beyaz %8 dolgu ve ince ışık kenarı.
    @ViewBuilder
    func glassCard(radius: CGFloat = Theme.tileRadius) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular, in: shape)
        } else {
            self.background(.ultraThinMaterial, in: shape)
                .background(Theme.glass, in: shape)
                .overlay(shape.strokeBorder(Theme.glassStroke, lineWidth: 1))
        }
    }
}

/// Yapım sayfası ve kaynaklar için sabit zemin (Stremio gibi, 3.30): yapımın geniş görseli bütün ekranı kaplar, soldan ve
/// alttan koyulaşır; içerik üstünde kayar. Görsel yoksa ortam zemini.
struct BackdropBackground: View {
    let path: String?

    var body: some View {
        if let url = TMDBImage.backdrop(path) {
            GeometryReader { geo in
                ZStack {
                    Theme.background
                    RemoteImage(url: url) { image in
                        image.resizable().aspectRatio(contentMode: .fill)
                    } placeholder: {
                        Color.clear
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
                    .opacity(0.55)
                    // Okunurluk: soldan ve alttan zemine koyulaşır.
                    LinearGradient(
                        colors: [Theme.background.opacity(0.92), Theme.background.opacity(0.55), Theme.background.opacity(0.25)],
                        startPoint: .leading, endPoint: .trailing
                    )
                    LinearGradient(
                        stops: [.init(color: .clear, location: 0), .init(color: Theme.background.opacity(0.55), location: 0.55), .init(color: Theme.background, location: 1)],
                        startPoint: .top, endPoint: .bottom
                    )
                }
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
        } else {
            AmbientBackground()
        }
    }
}
