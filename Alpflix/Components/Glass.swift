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
    /// Görselin baskın rengi (3.37): ortam ışığı afişten renk alır; turuncu vurgu düğmelerde kalır.
    @State private var tint: Color?

    var body: some View {
        if let url = TMDBImage.backdropLarge(path) {
            GeometryReader { geo in
                ZStack {
                    Theme.background
                    RemoteImage(url: url, onImage: { image in
                        guard let path else { return }
                        ImageTint.record(image, path: path)
                        if tint == nil { withAnimation(.easeOut(duration: 0.5)) { tint = ImageTint.color(for: path) } }
                    }) { image in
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
                    // Afişin renginde sabit, yumuşak ışık: solda altta ve sağda ortada (animasyonsuz).
                    if let tint {
                        RadialGradient(colors: [tint.opacity(0.42), tint.opacity(0)], center: UnitPoint(x: 0.08, y: 0.92),
                                       startRadius: 0, endRadius: max(geo.size.width, geo.size.height) * 0.75)
                        RadialGradient(colors: [tint.opacity(0.22), tint.opacity(0)], center: UnitPoint(x: 0.95, y: 0.45),
                                       startRadius: 0, endRadius: max(geo.size.width, geo.size.height) * 0.55)
                    }
                }
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .onAppear { if tint == nil { tint = ImageTint.color(for: path) } }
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

// MARK: - Yeni tarz ortak parçalar (3.36)

/// Cam bölümlü seçici (Keşfet'teki film/dizi seçici gibi): seçili dilim açık cam, en az 40 pt.
struct GlassSegmented<Value: Hashable>: View {
    let options: [(String, Value)]
    @Binding var selection: Value

    var body: some View {
        HStack(spacing: 4) {
            ForEach(options.indices, id: \.self) { index in
                let option = options[index]
                let selected = option.1 == selection
                Button { selection = option.1 } label: {
                    Text(option.0)
                        .font(Theme.body(15).weight(selected ? .semibold : .regular))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(selected ? Theme.glassHigh : Color.clear, in: Capsule())
                        .foregroundStyle(selected ? Theme.text : Theme.textSecondary)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Theme.glass, in: Capsule())
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
    }
}

/// Seçilebilir hap (durum, tür süzgeçleri): seçiliyse turuncu, değilse cam; isteğe bağlı sayı.
struct GlassChip: View {
    let title: String
    var count: Int? = nil
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(title).font(Theme.body(14).weight(selected ? .semibold : .regular))
                if let count {
                    Text("\(count)").font(Theme.mono(11)).foregroundStyle(selected ? Theme.onAccent.opacity(0.8) : Theme.textSecondary)
                }
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 40)
            .background(selected ? Theme.accent : Theme.glass, in: Capsule())
            .overlay(Capsule().strokeBorder(selected ? Color.clear : Color.white.opacity(0.12), lineWidth: 1))
            .foregroundStyle(selected ? Theme.onAccent : Theme.text)
        }
        .buttonStyle(.plain)
    }
}

/// Başlıktaki cam yuvarlak simge düğmesinin görünümü (44 pt). NavigationLink ya da Button içinde etiket olarak.
struct GlassCircleIcon: View {
    let icon: String
    var tint: Color = Theme.text

    var body: some View {
        Image(systemName: icon)
            .font(.system(size: Theme.s(16), weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: Theme.s(44), height: Theme.s(44))
            .glassCapsule()
            .contentShape(Circle())
    }
}

/// Başlıktaki cam yazılı düğme görünümü (44 pt hap).
struct GlassPillLabel: View {
    let title: String
    var icon: String? = nil

    var body: some View {
        HStack(spacing: 6) {
            if let icon { Image(systemName: icon) }
            Text(title)
        }
        .font(Theme.body(14).weight(.medium))
        .padding(.horizontal, 16)
        .frame(minHeight: Theme.s(44))
        .glassCapsule()
        .foregroundStyle(Theme.text)
    }
}

/// Bölüm başlığı (cam kartların üstünde): küçük büyük harfli etiket, isteğe bağlı sayı.
struct GlassSectionLabel: View {
    let text: String
    var detail: String? = nil
    var accent = false

    var body: some View {
        HStack(spacing: 8) {
            Text(text.uppercaseTr).font(Theme.body(12).weight(.semibold)).tracking(0.6)
                .foregroundStyle(accent ? Theme.accent : Theme.textSecondary)
            if let detail { Text(detail).font(Theme.mono(12)).foregroundStyle(Theme.textSecondary) }
            Spacer(minLength: 0)
        }
    }
}

/// Satırları alt alta tutan cam kart; satırlar arasında ince çizgi.
struct GlassList<Item: Identifiable, Row: View>: View {
    let items: [Item]
    @ViewBuilder let row: (Item) -> Row

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                if index > 0 { Rectangle().fill(Theme.hairline).frame(height: 1).padding(.leading, 14) }
                row(item).padding(.horizontal, 14).padding(.vertical, 10)
            }
        }
        .glassCard(radius: 18)
    }
}

extension View {
    /// İtilen sayfalar (İstatistikler, Takvim, Listeler…): gezinme çubuğu saydam, geri düğmesi kalır, başlık içerikte
    /// `PageHeader` ile büyük yazılır (çubukta tekrar edilmez). [title] geri düğmesi ve Mac pencere adı için.
    func glassPage(_ title: String) -> some View {
        self
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .principal) { Text(verbatim: "") } }
            .toolbarBackground(.hidden, for: .navigationBar)
            .background(AmbientBackground())
    }
}

extension View {
    /// Liste/form sayfaları (Ayarlar gibi; 3.36): büyük başlık, ortam zemini, rozetli satır simgeleri.
    func formPage(_ title: String) -> some View {
        self
            .scrollContentBackground(.hidden)
            .background(AmbientBackground())
            .labelStyle(BadgeLabelStyle())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.large)
    }
}
