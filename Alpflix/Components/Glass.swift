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

/// Sekme ana sayfalarının büyük başlığı (3.34, yeni tarz): solda başlık (isteğe bağlı alt satır), sağda cam düğmeler.
struct PageHeader<Trailing: View>: View {
    let title: String
    var subtitle: String? = nil
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Theme.title(34)).tracking(-0.8).foregroundStyle(Theme.text)
                if let subtitle {
                    Text(subtitle).font(Theme.mono(12)).foregroundStyle(Theme.textSecondary)
                }
            }
            Spacer(minLength: 8)
            trailing()
        }
        .padding(.horizontal, Theme.gutter)
    }
}

extension PageHeader where Trailing == EmptyView {
    init(title: String, subtitle: String? = nil) {
        self.init(title: title, subtitle: subtitle) { EmptyView() }
    }
}

/// Cam kısayol kutusu: turuncu tonlu simge rozeti ve ad (Kütüphane, Keşfet araçları). En az 60 pt yükseklik.
struct GlassTile: View {
    let title: String
    let icon: String

    var body: some View {
        HStack(spacing: 12) {
            IconBadge(icon: icon)
            Text(title).font(Theme.body(15).weight(.medium)).foregroundStyle(Theme.text).lineLimit(1)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.system(size: Theme.s(12), weight: .semibold)).foregroundStyle(Theme.textSecondary)
        }
        .padding(.horizontal, 14)
        .frame(minHeight: Theme.s(60))
        .glassCard(radius: 18)
        .contentShape(RoundedRectangle(cornerRadius: 18))
        .hoverEffect(.lift)
    }
}

/// Turuncu tonlu, yuvarlatılmış kare içinde simge (ayar satırları ve kısayollar).
struct IconBadge: View {
    let icon: String
    var size: CGFloat = 34

    var body: some View {
        Image(systemName: icon)
            .font(.system(size: Theme.s(size * 0.45), weight: .semibold))
            .foregroundStyle(Theme.accent)
            .frame(width: Theme.s(size), height: Theme.s(size))
            .background(Theme.accent.opacity(0.14), in: RoundedRectangle(cornerRadius: Theme.s(size * 0.3), style: .continuous))
    }
}

/// Liste ve formlardaki `Label`'lar için: simge rozet içinde, yazı yanında (Ayarlar, takvim, istatistik satırları).
struct BadgeLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 12) {
            configuration.icon
                .font(.system(size: Theme.s(15), weight: .semibold))
                .foregroundStyle(Theme.accent)
                .frame(width: Theme.s(32), height: Theme.s(32))
                .background(Theme.accent.opacity(0.14), in: RoundedRectangle(cornerRadius: Theme.s(9), style: .continuous))
            configuration.title
        }
        .frame(minHeight: 44)
    }
}
