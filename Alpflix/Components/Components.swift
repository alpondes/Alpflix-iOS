import SwiftUI

/// Afiş görseli: yüklenirken ve yoksa sakin bir zemin ve ad.
struct PosterImage: View {
    let path: String?
    let title: String
    var size: String = "w342"

    /// Mac'te afişler büyük: bir üst boy (net görünsün; 3.37).
    private var resolvedSize: String { Platform.isMac && size == "w342" ? "w500" : size }

    var body: some View {
        ZStack {
            // Yüklenirken afişin kendi renginde sakin bir zemin (bilinmiyorsa yoldan türetilen ton); ad yalnız afiş yoksa.
            RoundedRectangle(cornerRadius: Theme.posterRadius).fill(ImageTint.placeholder(for: path))
            if let url = TMDBImage.poster(path, size: resolvedSize) {
                RemoteImage(url: url, onImage: { image in if let path { ImageTint.record(image, path: path) } }) { image in
                    image.resizable().aspectRatio(contentMode: .fill)
                } placeholder: {
                    Color.clear
                }
            } else {
                Text(title)
                    .font(Theme.body(12))
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(8)
            }
        }
        .aspectRatio(2.0 / 3.0, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: Theme.posterRadius))
        .overlay(RoundedRectangle(cornerRadius: Theme.posterRadius).strokeBorder(Theme.hairline, lineWidth: 1))
    }
}

/// Afiş, altında ad ve alt yazı; isteğe bağlı ilerleme çubuğu.
struct PosterCard: View {
    let ref: MediaRef
    var subtitle: String? = nil
    var progress: Double? = nil
    /// nil: bulunduğu yere yayılır (ızgara).
    var width: CGFloat? = Theme.posterWidth
    @Environment(\.horizontalSizeClass) private var sizeClass

    /// Satır afişi iPad'de daha geniş.
    private var resolvedWidth: CGFloat? {
        guard let width else { return nil }
        return width == Theme.posterWidth ? PosterSize.rowWidth(regular: sizeClass == .regular) : width
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ZStack(alignment: .bottom) {
                PosterImage(path: ref.posterPath, title: ref.title)
                if let progress {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Rectangle().fill(Color.black.opacity(0.4))
                            Rectangle().fill(Theme.accent).frame(width: geo.size.width * min(max(progress, 0), 1))
                        }
                    }
                    .frame(height: 4)
                    .clipShape(RoundedRectangle(cornerRadius: 2))
                    .padding(6)
                }
            }
            // Ada her zaman iki satır ayrılır: kısa ve uzun adlı kartlar aynı boyda, afişler aynı hizada.
            Text(ref.title)
                .font(Theme.titleSerif(15))
                .foregroundStyle(Theme.text)
                .lineLimit(2, reservesSpace: true)
                .padding(.top, 6)
                .multilineTextAlignment(.leading)
            if let subtitle {
                Text(subtitle)
                    .font(Theme.mono(11))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
            }
        }
        .frame(width: resolvedWidth, alignment: .topLeading)
        .frame(maxWidth: resolvedWidth == nil ? .infinity : nil, alignment: .topLeading)
        // İmleç (Mac, iPad'de fare) üzerine gelince hafif vurgu.
        .contentShape(.hoverEffect, RoundedRectangle(cornerRadius: Theme.posterRadius))
        .hoverEffect(.highlight)
    }
}

struct SectionTitle: View {
    let text: String
    /// Kenar boşluğunu kendisi verir; zaten boşluklu bir kabın içindeyse `false` (çift girinti olmasın).
    var inset = true

    var body: some View {
        Text(text)
            .font(Theme.title(22))
            .tracking(-0.2)
            .foregroundStyle(Theme.text)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, inset ? Theme.gutter : 0)
    }
}

/// Başlık ve yatay afiş sırası; dokununca yapımın sayfası açılır.
struct MediaRow: View {
    let title: String
    let items: [MediaRef]
    /// Kenar boşluğu (yapım sayfası iPad/Mac'te daha geniş boşluk verir).
    var gutter: CGFloat = Theme.gutter
    /// Başlığın sağında "Tümü ›": satırın yapımları ızgarada (ana sayfa, 3.29).
    var seeAll = false
    /// İlk 10 numaralı büyük kartlarla (Netflix'teki gibi; 3.37).
    var ranked = false

    var body: some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    SectionTitle(text: title, inset: false)
                    if seeAll && items.count > 4 {
                        NavigationLink(value: RowGridRoute(title: title, items: items)) {
                            HStack(spacing: 3) {
                                Text(L.seeAll)
                                Image(systemName: "chevron.right").font(.system(size: Theme.s(11), weight: .semibold))
                            }
                            .font(Theme.body(14).weight(.medium))
                            .foregroundStyle(Theme.textSecondary)
                            .fixedSize()
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("row.all")
                    }
                }
                .padding(.horizontal, gutter)
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 14) {
                        // Afiş altında yalnız ad (3.37: yıl gibi tekrar eden yazılar kaldırıldı; afiş konuşsun).
                        ForEach(Array((ranked ? Array(items.prefix(10)) : items).enumerated()), id: \.element.id) { index, ref in
                            NavigationLink(value: ref) {
                                if ranked {
                                    RankedPosterCard(rank: index + 1, ref: ref)
                                } else {
                                    PosterCard(ref: ref)
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("row.poster")
                        }
                    }
                    .padding(.horizontal, gutter)
                    .padding(.bottom, 6)
                }
            }
        }
    }
}

/// Numaralı afiş (Top 10, 3.37): afişin solunda, kısmen arkasında iri, dış çizgili sıra numarası.
struct RankedPosterCard: View {
    let rank: Int
    let ref: MediaRef
    var title: String? = nil
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        let width = PosterSize.rowWidth(regular: sizeClass == .regular)
        HStack(alignment: .bottom, spacing: -width * 0.16) {
            RankNumeral(rank: rank, height: width * 1.05)
            PosterImage(path: ref.posterPath, title: title ?? ref.title)
                .frame(width: width)
                .shadow(color: .black.opacity(0.45), radius: 10, x: -4, y: 4)
        }
        .padding(.bottom, 4)
        .contentShape(Rectangle())
        .hoverEffect(.lift)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(rank). \(title ?? ref.title)")
    }
}

/// İri sıra numarası: koyu dolgu, gri dış çizgi (çizgi, metnin sekiz yöne kaydırılmış kopyalarıyla).
struct RankNumeral: View {
    let rank: Int
    let height: CGFloat

    var body: some View {
        let font = Font.custom("Geist", size: height).weight(.black)
        let stroke = max(1.5, height / 70)
        ZStack {
            ForEach(0..<8, id: \.self) { i in
                let angle = Double(i) * .pi / 4
                Text("\(rank)").font(font)
                    .foregroundStyle(rank == 1 ? Theme.accent.opacity(0.9) : Theme.textSecondary.opacity(0.75))
                    .offset(x: cos(angle) * stroke, y: sin(angle) * stroke)
            }
            Text("\(rank)").font(font).foregroundStyle(Theme.background)
        }
        .tracking(-height * 0.08)
        .lineLimit(1)
        .fixedSize()
        .frame(height: height * 0.82, alignment: .bottom)
        .offset(y: height * 0.1)
    }
}

/// Afiş boyutları: iPhone, iPad ve Mac (Mac'te "Designed for iPad" penceresi geniş; afişler daha büyük, kullanıcı isteği).
enum PosterSize {
    /// Yatay satırlardaki afiş genişliği.
    static func rowWidth(regular: Bool) -> CGFloat {
        if Platform.isMac { return Theme.posterWidthMac }
        return regular ? Theme.posterWidthWide : Theme.posterWidth
    }

    /// Liste satırlarındaki küçük afiş (genişlik; yükseklik 1,5 katı).
    static var thumb: CGFloat { Platform.isMac ? 76 : 56 }
    /// Seri bölümündeki numaralı afiş.
    static var series: CGFloat { Platform.isMac ? 150 : 112 }

    /// Mac'te büyütülen sabit görsel ölçüsü (iPhone/iPad'de aynı).
    static func mac(_ value: CGFloat) -> CGFloat { Platform.isMac ? value * 1.45 : value }

    /// Afiş ızgarası sütunları.
    static func grid(regular: Bool) -> [GridItem] {
        if Platform.isMac { return [GridItem(.adaptive(minimum: 180, maximum: 240), spacing: 16, alignment: .top)] }
        return [GridItem(.adaptive(minimum: 110, maximum: 160), spacing: 12, alignment: .top)]
    }
}

/// "Tümü ›" rotası (değer tabanlı; bkz. `AppDestinations`).
struct RowGridRoute: Hashable {
    let title: String
    let items: [MediaRef]
}

/// Bir satırın bütün yapımları ızgarada ("Tümü ›").
struct RowGridView: View {
    let title: String
    let items: [MediaRef]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.s(14)) {
                PageHeader(title: title, subtitle: L.libraryCount(items.count)).padding(.top, 4)
                PosterGrid(items: items, trailerPreviews: true)
            }
            .padding(.bottom, 24)
        }
        .glassPage(title)
    }
}

/// Afiş ızgarası (keşfet, arama, kütüphane).
struct PosterGrid: View {
    let items: [MediaRef]
    /// Basılı tutunca fragman önizlemesi ve kısa menü (Keşfet; 8.6).
    var trailerPreviews = false
    var onAppearLast: (() -> Void)? = nil

    @Environment(\.horizontalSizeClass) private var sizeClass
    private var columns: [GridItem] { PosterSize.grid(regular: sizeClass == .regular) }

    var body: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: 18) {
            ForEach(items) { ref in
                NavigationLink(value: ref) {
                    PosterCard(ref: ref, subtitle: ref.year.map { String($0) }, width: nil)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("grid.poster")
                .modifier(TrailerPreviewMenu(ref: ref, enabled: trailerPreviews))
                .onAppear { if ref == items.last { onAppearLast?() } }
            }
        }
        .padding(.horizontal, Theme.gutter)
    }
}

struct MessageView: View {
    let text: String
    var retry: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 12) {
            Text(text)
                .font(Theme.body(15))
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
            if let retry {
                Button(L.retry, action: retry)
                    .buttonStyle(.bordered)
                    .tint(Theme.accent)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity)
    }
}

func errorText(_ error: Error) -> String {
    if error is TMDBError { return L.errorNoToken }
    return L.errorNetwork
}

/// Geniş görsel: verilen yüksekliğe doldurulur ve kırpılır; doğal genişliği yerleşimi büyütmez
/// (2.1 taşma düzeltmesi: görsel sütunu ekrandan taşırıyordu).
struct BackdropImage: View {
    let url: URL?
    let height: CGFloat

    var body: some View {
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .overlay {
                RemoteImage(url: url) { image in
                    image.resizable().aspectRatio(contentMode: .fill)
                } placeholder: {
                    Theme.surface
                }
            }
            .clipped()
    }
}

/// Ana sayfanın en üstündeki öne çıkan yapım: durum çubuğunun altına uzanan görsel, üstte düğmeler,
/// zemine geçiş, ad ve eylemler. Filmde "İzle" kaynakları, dizide yapım sayfasını açar; "Listem"
/// İzleyeceğim durumunu değiştirir.
struct HeroBanner<TopBar: View>: View {
    let ref: MediaRef
    var topInset: CGFloat = 0
    @ViewBuilder var topBar: () -> TopBar
    @Environment(LibraryStore.self) private var store
    @Environment(\.horizontalSizeClass) private var sizeClass
    /// Başlık logosu (7.5); yüklenene kadar yazı.
    @State private var logo: String?

    var body: some View {
        let height: CGFloat = (sizeClass == .regular ? 500 : 460) + topInset
        ZStack(alignment: .bottomLeading) {
            BackdropImage(url: TMDBImage.backdrop(ref.backdropPath), height: height)
            LinearGradient(
                stops: [
                    .init(color: Theme.background.opacity(0.55), location: 0),
                    .init(color: .clear, location: 0.22),
                    .init(color: .clear, location: 0.42),
                    .init(color: Theme.background.opacity(0.8), location: 0.75),
                    .init(color: Theme.background, location: 1),
                ],
                startPoint: .top, endPoint: .bottom
            )
            VStack(alignment: .leading, spacing: 12) {
                if logo != nil {
                    TitleLogo(path: logo, title: ref.title, font: Theme.title(sizeClass == .regular ? 44 : 34),
                              height: sizeClass == .regular ? 120 : 96, maxWidth: sizeClass == .regular ? 420 : 280)
                } else {
                    Text(ref.title)
                        .font(Theme.title(sizeClass == .regular ? 44 : 34))
                        .tracking(-0.4)
                        .foregroundStyle(Theme.text)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text([ref.type == .tv ? L.typeSeries : L.typeMovie, ref.year.map(String.init)].compactMap { $0 }.joined(separator: " · "))
                    .font(Theme.mono(12))
                    .foregroundStyle(Theme.textSecondary)
                HStack(spacing: 10) {
                    if ref.type == .movie {
                        NavigationLink(value: SourcesRoute(ref: ref, imdbId: nil, season: nil, episode: nil, auto: true)) {
                            heroButton(L.heroWatch, "play.fill", primary: true)
                        }
                    } else {
                        NavigationLink(value: ref) { heroButton(L.heroEpisodes, "play.fill", primary: true) }
                    }
                    let saved = store.status(ref) == .PLAN_TO_WATCH
                    Button {
                        store.setStatus(ref, saved ? nil : .PLAN_TO_WATCH)
                    } label: {
                        heroButton(saved ? L.heroSaved : L.heroSave, saved ? "checkmark" : "plus", primary: false)
                    }
                    NavigationLink(value: ref) {
                        Image(systemName: "info")
                            .font(.system(size: Theme.s(17), weight: .semibold))
                            .foregroundStyle(Theme.text)
                            .frame(width: 46, height: 46)
                            .glassCapsule()
                    }
                    .accessibilityLabel(ref.type == .tv ? L.seriesDetails : L.movieDetails)
                }
                .buttonStyle(.plain)
            }
            .frame(maxWidth: 640, alignment: .leading)
            .padding(.horizontal, Theme.gutter)
            .padding(.bottom, 8)
        }
        .frame(height: height)
        .overlay(alignment: .topTrailing) {
            topBar()
                .padding(.top, topInset + 6)
                .padding(.trailing, Theme.gutter)
        }
        .task(id: ref.id) { logo = await TMDBClient.shared.logo(ref) }
    }

    /// Birincil: açık renkli dolu hap; ikincil: cam hap (2.0).
    @ViewBuilder
    private func heroButton(_ title: String, _ icon: String, primary: Bool) -> some View {
        let label = Label(title, systemImage: icon)
            .font(Theme.body(15).weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, 18)
            .frame(height: 46)
        if primary {
            label
                .background(Theme.text, in: Capsule())
                .foregroundStyle(Theme.background)
        } else {
            label
                .foregroundStyle(Theme.text)
                .glassCapsule()
        }
    }
}

/// Yapımın adı: TMDB'de uygun logo varsa logo (adla aynı dil kuralı, yalnız PNG), yoksa ya da yüklenemezse yazı
/// (Android `TitleLogoOrText`). Logo gelene kadar yazı görünür; logo `height` yüksekliğe sığdırılır, sola dayalı.
struct TitleLogo: View {
    let path: String?
    let title: String
    let font: Font
    let height: CGFloat
    var maxWidth: CGFloat = 320

    var body: some View {
        if let url = TMDBImage.titleLogo(path) {
            RemoteImage(url: url) { image in
                image.resizable().scaledToFit()
                    .frame(maxWidth: maxWidth, maxHeight: height, alignment: .bottomLeading)
                    .frame(height: height, alignment: .bottomLeading)
                    .accessibilityLabel(title)
            } placeholder: {
                text
            }
        } else {
            text
        }
    }

    private var text: some View {
        Text(title).font(font).foregroundStyle(Theme.text).lineLimit(3)
    }
}
