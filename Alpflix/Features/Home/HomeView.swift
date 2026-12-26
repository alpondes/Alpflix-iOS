import SwiftUI

/// "İzlemeye devam et" satırındaki kart: yarım kalan ya da sıradaki bölüm.
struct ContinueItem: Identifiable, Hashable {
    let ref: MediaRef
    let imdbId: String?
    let season: Int?
    let episode: Int?
    let progress: Double?
    let startMs: Int64
    let subtitle: String
    let at: Date

    var id: String { ref.id }
    var route: SourcesRoute { SourcesRoute(ref: ref, imdbId: imdbId, season: season, episode: episode, startMs: startMs, auto: true) }
}

/// Mevsimlik satır: tarihine göre tek tema (yoksa satır görünmez).
struct SeasonalTheme {
    let title: String
    let keyword: String?
    let genre: Int?

    static func current(_ date: Date = Date()) -> SeasonalTheme? {
        let c = Calendar.current.dateComponents([.month, .day], from: date)
        guard let month = c.month, let day = c.day else { return nil }
        switch (month, day) {
        case (12, _), (1, 1...6): return SeasonalTheme(title: L.seasonalNewYear, keyword: "christmas", genre: nil)
        case (10, 15...31), (11, 1...2): return SeasonalTheme(title: L.seasonalHalloween, keyword: "halloween", genre: nil)
        case (2, 1...14): return SeasonalTheme(title: L.seasonalValentine, keyword: nil, genre: 10749)
        case (6...8, _): return SeasonalTheme(title: L.seasonalSummer, keyword: "summer", genre: nil)
        default: return nil
        }
    }
}

@MainActor
@Observable
final class HomeModel {
    var trending: [MediaRef] = []
    var movies: [MediaRef] = []
    var series: [MediaRef] = []
    var turkeyPlatforms: [MediaRef] = []
    var turkishSeries: [MediaRef] = []
    var turkishMovies: [MediaRef] = []
    var seasonal: [MediaRef] = []
    var seasonalTitle: String?
    var followingNew: [MediaRef] = []
    var continueItems: [ContinueItem] = []
    var error: String?
    private var loaded = false

    func load(force: Bool = false) async {
        guard force || !loaded else { return }
        do {
            async let t = TMDBClient.shared.trending()
            async let m = TMDBClient.shared.list(.movie, "popular")
            async let s = TMDBClient.shared.list(.tv, "popular")
            trending = try await t
            movies = try await TMDBClient.shared.names(m.results, fallback: .movie)
            series = try await TMDBClient.shared.names(s.results, fallback: .tv)
            error = nil
            loaded = true
        } catch {
            self.error = errorText(error)
        }
        // Ek satırlar aynı anda yüklenir.
        let theme = SeasonalTheme.current()
        async let turkey = try? TMDBClient.shared.turkeyPlatformsPopular()
        async let trSeries = try? TMDBClient.shared.turkish(.tv)
        async let trMovies = try? TMDBClient.shared.turkish(.movie)
        async let season = Self.seasonalItems(theme)
        turkeyPlatforms = await turkey ?? turkeyPlatforms
        turkishSeries = await trSeries ?? turkishSeries
        turkishMovies = await trMovies ?? turkishMovies
        seasonalTitle = theme?.title
        seasonal = await season ?? []
    }

    private static func seasonalItems(_ theme: SeasonalTheme?) async -> [MediaRef]? {
        guard let theme else { return [] }
        if let keyword = theme.keyword { return try? await TMDBClient.shared.keywordMovies(keyword) }
        if let genre = theme.genre { return try? await TMDBClient.shared.genreMovies(genre) }
        return []
    }

    /// Takip edilen kişilerin son 90 günde çıkan ya da yakında çıkacak yapımları.
    func loadFollowing(_ people: [FollowedPerson]) async {
        guard !people.isEmpty else {
            followingNew = []
            return
        }
        let from = Date().addingTimeInterval(-90 * 86400)
        var found: [(MediaRef, Date)] = []
        let persons: [TMDBPerson?] = await Array(people.prefix(30)).concurrentMap { try? await TMDBClient.shared.person($0.id) }
        for p in persons.compactMap({ $0 }) {
            let credits = (p.combinedCredits?.cast ?? []) + (p.combinedCredits?.crew ?? []).filter { $0.job == "Director" }
            for credit in credits {
                guard let ref = credit.ref, let date = dateOf(credit.date), date >= from, ref.posterPath != nil,
                      !found.contains(where: { $0.0.id == ref.id }) else { continue }
                found.append((ref, date))
            }
        }
        followingNew = found.sorted { $0.1 > $1.1 }.map { $0.0 }
    }

    /// Yarım kalanlar ve son 30 günde izlenen dizilerin sıradaki bölümleri, son etkinliğe göre.
    func refreshContinue(_ store: LibraryStore) async {
        var items: [ContinueItem] = store.resumeItems().map { p in
            let left = max(1, Int((p.durationMs - p.positionMs) / 60_000))
            let code = (p.season != nil && p.episode != nil) ? episodeCode(p.season!, p.episode!) + " · " : ""
            return ContinueItem(ref: p.ref, imdbId: p.imdbId, season: p.season, episode: p.episode, progress: p.fraction,
                                startMs: p.positionMs, subtitle: code + L.minutesLeft(left), at: p.updatedAt)
        }
        let resuming = Set(items.filter { $0.ref.type == .tv }.map(\.ref.tmdbId))
        let recent = Array(store.recentSeries().prefix(20)).filter { !resuming.contains($0.0.tmdbId) }
        // Dizi bilgileri aynı anda; sonra sırayla işlenir.
        let details: [TMDBDetail?] = await recent.concurrentMap { try? await TMDBClient.shared.detail(.tv, $0.0.tmdbId) }
        for (index, (ref, at)) in recent.enumerated() {
            guard let detail = details[index] else { continue }
            let aired = NextEpisode.aired(seasons: detail.regularSeasons, last: detail.lastEpisodeToAir)
            store.refreshSeriesStatus(detail.ref(.tv), aired: aired)
            guard let next = NextEpisode.target(aired: aired, watched: store.watchedEpisodes(ref.tmdbId)) else { continue }
            let full = detail.ref(.tv)
            store.updateRef(full)
            items.append(ContinueItem(ref: full, imdbId: detail.imdb, season: next.season, episode: next.episode, progress: nil,
                                      startMs: 0, subtitle: L.nextUp(episodeCode(next.season, next.episode)), at: at))
        }
        // Yarım kalanların eksik kart bilgisi (yedekten gelenler) tamamlanır.
        for (index, item) in items.enumerated() where item.ref.posterPath == nil {
            if let detail = try? await TMDBClient.shared.detail(item.ref.type, item.ref.tmdbId) {
                let full = detail.ref(item.ref.type)
                store.updateRef(full)
                items[index] = ContinueItem(ref: full, imdbId: item.imdbId ?? detail.imdb, season: item.season, episode: item.episode,
                                            progress: item.progress, startMs: item.startMs, subtitle: item.subtitle, at: item.at)
            }
        }
        // Aynı yapımın birden çok yarım bölümü tek kart (aynı kimlik satırda boş kart bırakıyordu).
        var seen = Set<String>()
        continueItems = items.sorted { $0.at > $1.at }.filter { seen.insert($0.id).inserted }
        WidgetFeed.update(continue: continueItems)
    }
}

struct HomeView: View {
    @Environment(LibraryStore.self) private var store
    @Environment(ProfileStore.self) private var profiles
    @State private var model = HomeModel()
    /// "İzlemeye devam et"te basılı tutup Detaylar: yapımın sayfası.
    @State private var detailsRef: MediaRef?
    var network = NetworkStatus.shared
    var downloads = DownloadStore.shared
    @State private var playingLocal: PlayRequest?

    private var continueKey: String {
        "\(profiles.activeId)|\(store.events.count)|\(store.progress.count)|\(store.dismissedContinue.count)|\(store.progress.values.map(\.updatedAt).max()?.timeIntervalSince1970 ?? 0)"
    }

    var body: some View {
        // Öne çıkan görsel durum çubuğunun altına kadar uzanır; başlık çubuğu yerine kendi üst satırımız (2.1).
        GeometryReader { geo in
            let top = geo.safeAreaInsets.top
            ScrollView {
                // Stremio Board düzeni (kullanıcı kararı, 3.29): başlık ve arama, sonra satırlar; pano kutuları yok.
                VStack(alignment: .leading, spacing: Theme.s(30)) {
                    homeHeader.padding(.top, top + 12)
                    // İnternetsiz: indirilenler en üstte, tek dokunuşla oynar.
                    if !network.online { offlineSection }
                    if let error = model.error, network.online {
                        MessageView(text: error) { Task { await model.load(force: true) } }
                    }
                    ForEach(store.homeRows.filter { !store.isHomeRowHidden($0) }) { row in
                        rowView(row)
                    }
                }
                .frame(width: geo.size.width)
                .padding(.bottom, 16)
            }
            .ignoresSafeArea(edges: .top)
        }
        .navigationTitle(L.tabHome)
        .toolbar(.hidden, for: .navigationBar)
        .refreshable {
            await model.load(force: true)
            await model.refreshContinue(store)
        }
        .task { await model.load() }
        .navigationDestination(item: $detailsRef) { DetailView(ref: $0) }
        .fullScreenCover(item: $playingLocal) { request in PlaybackScreen(request: request).environment(store) }
        .onChange(of: network.online) { _, online in
            // Bağlantı gelince boş kalan satırlar yeniden yüklenir.
            if online { Task { await model.load(force: true) } }
        }
        .task(id: store.followingPeople.count) { await model.loadFollowing(store.following) }
        .task { await EpisodeAlerts.refreshIfNeeded(store) }
        // Haberler (3.37): açılıştan birkaç saniye sonra, sayfanın kendi istekleri önce gitsin.
        .task {
            NewsStore.shared.load(for: store)
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            await NewsStore.shared.refresh(store)
        }
        .task { await store.fillMissingPosters() }
        .task(id: continueKey) { await model.refreshContinue(store) }
    }
}

extension HomeView {
    /// Üst satır: başlık, arama (Ara sekmesini açar), takvim ve profil.
    var homeHeader: some View {
        HStack(alignment: .center, spacing: 10) {
            Text(L.tabHome).font(Theme.title(34)).tracking(-0.8).foregroundStyle(Theme.text)
            Spacer(minLength: 8)
            HomeSearchButton()
            HomeTopButtons(glass: true)
        }
        .padding(.horizontal, Theme.gutter)
    }
    /// Çevrimdışı bölüm: uyarı, İndirilenler bağlantısı ve inmiş yapımlar (dokununca kaldığı yerden oynar).
    @ViewBuilder
    var offlineSection: some View {
        let ready = downloads.items.filter { $0.state == .done }
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "wifi.slash").foregroundStyle(Theme.textSecondary)
                Text(L.offlineBanner).font(Theme.body(14)).foregroundStyle(Theme.textSecondary)
                Spacer(minLength: 0)
                NavigationLink(value: LibraryRoute.downloads) {
                    Text(L.downloads).font(Theme.body(14).weight(.semibold)).foregroundStyle(Theme.accent)
                }
            }
            .padding(.horizontal, Theme.gutter)
            if ready.isEmpty {
                Text(L.offlineNoDownloads).font(Theme.body(13)).foregroundStyle(Theme.textSecondary).padding(.horizontal, Theme.gutter)
            } else {
                SectionTitle(text: L.downloads)
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 14) {
                        ForEach(ready) { item in
                            Button {
                                let start = store.progress(item.ref, season: item.season, episode: item.episode)?.positionMs ?? 0
                                playingLocal = downloads.playRequest(item, startMs: start)
                            } label: {
                                PosterCard(ref: item.ref, subtitle: item.season.flatMap { s in item.episode.map { episodeCode(s, $0) } } ?? item.ref.year.map(String.init))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, Theme.gutter)
                }
            }
        }
    }

    @ViewBuilder
    func rowView(_ row: HomeRow) -> some View {
        switch row {
        case .pinned: MediaRow(title: L.homePinned, items: store.pinned, seeAll: true)
        case .continueWatching:
            let items = model.continueItems.filter { !store.isHidden($0.ref) }
            if !items.isEmpty {
                ContinueRow(items: items, onDetails: { detailsRef = $0.ref }) { store.dismissContinue($0.ref.id) }
            }
        case .watchlist: MediaRow(title: L.watchlist, items: store.titles(with: .PLAN_TO_WATCH).map(\.ref), seeAll: true)
        case .seasonal: MediaRow(title: model.seasonalTitle ?? "", items: store.visible(model.seasonal), seeAll: true)
        case .trending: MediaRow(title: L.trending, items: store.visible(model.trending), seeAll: true, ranked: true)
        case .turkeyPlatforms: MediaRow(title: L.homeTurkeyPlatforms, items: store.visible(model.turkeyPlatforms), seeAll: true)
        case .turkishSeries: MediaRow(title: L.homeTurkishSeries, items: store.visible(model.turkishSeries), seeAll: true)
        case .turkishMovies: MediaRow(title: L.homeTurkishMovies, items: store.visible(model.turkishMovies), seeAll: true)
        case .popularMovies: MediaRow(title: L.popularMovies, items: store.visible(model.movies), seeAll: true)
        case .popularSeries: MediaRow(title: L.popularSeries, items: store.visible(model.series), seeAll: true)
        case .following: MediaRow(title: L.homeFollowing, items: store.visible(model.followingNew), seeAll: true)
        }
    }
}

/// Yatay "İzlemeye devam et": dokununca kaynaklar (kaldığı yerden), basılı tutunca kaldırma.
struct ContinueRow: View {
    let items: [ContinueItem]
    let onDetails: (ContinueItem) -> Void
    let onRemove: (ContinueItem) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: L.continueWatching)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: Theme.s(14)) {
                    ForEach(items) { item in
                        NavigationLink(value: item.route) {
                            ContinueCard(item: item)
                        }
                        .accessibilityIdentifier("continue.card")
                        .overlay(alignment: .topTrailing) {
                            // İzlemeye devam et'ten kaldır (kullanıcı isteği, 3.33): görselin sağ üstünde.
                            Button { onRemove(item) } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: Theme.s(12), weight: .bold))
                                    .foregroundStyle(Theme.text)
                                    .frame(width: Theme.s(30), height: Theme.s(30))
                                    .background(Color.black.opacity(0.55), in: Circle())
                                    .overlay(Circle().strokeBorder(Color.white.opacity(0.2), lineWidth: 1))
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .padding(2)
                            .accessibilityLabel(L.removeFromContinue)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button { onDetails(item) } label: {
                                Label(item.ref.type == .tv ? L.seriesDetails : L.movieDetails, systemImage: "info.circle")
                            }
                            .accessibilityIdentifier("continue.details")
                            Button(role: .destructive) { onRemove(item) } label: {
                                Label(L.removeFromContinue, systemImage: "xmark.circle")
                            }
                        }
                    }
                }
                .padding(.horizontal, Theme.gutter)
            }
        }
    }
}

/// "İzlemeye devam et" kartı (Stremio gibi geniş): yapımın geniş görseli, altta ilerleme; altında ad ve bölüm/kalan süre.
struct ContinueCard: View {
    let item: ContinueItem
    @Environment(\.horizontalSizeClass) private var sizeClass

    private var width: CGFloat {
        if Platform.isMac { return 400 }
        return sizeClass == .regular ? 320 : 260
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .bottomLeading) {
                BackdropImage(url: TMDBImage.backdrop(item.ref.backdropPath ?? item.ref.posterPath), height: width * 9 / 16)
                LinearGradient(colors: [.clear, Color.black.opacity(0.55)], startPoint: .center, endPoint: .bottom)
                Image(systemName: "play.fill")
                    .font(.system(size: Theme.s(13), weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .frame(width: Theme.s(34), height: Theme.s(34))
                    .glassCapsule()
                    .padding(10)
                if let progress = item.progress {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Rectangle().fill(Color.white.opacity(0.22))
                            Rectangle().fill(Theme.accent).frame(width: geo.size.width * min(max(progress, 0), 1))
                        }
                    }
                    .frame(height: 3)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                }
            }
            .frame(width: width, height: width * 9 / 16)
            .clipShape(RoundedRectangle(cornerRadius: Theme.posterRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.posterRadius, style: .continuous).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
            .hoverEffect(.lift)
            Text(item.ref.title).font(Theme.titleSerif(16)).foregroundStyle(Theme.text).lineLimit(1).padding(.top, 4)
            Text(item.subtitle).font(Theme.mono(11)).foregroundStyle(Theme.textSecondary).lineLimit(1)
        }
        .frame(width: width, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Üst satırdaki arama: geniş ekranda yazılı cam hap, iPhone'da cam daire; Ara sekmesini açıp alanı odaklar.
struct HomeSearchButton: View {
    @Environment(\.horizontalSizeClass) private var sizeClass
    private var wide: Bool { Platform.isMac || sizeClass == .regular }

    var body: some View {
        Button { AppNavigation.shared.showSearch() } label: {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").font(.system(size: Theme.s(15), weight: .semibold))
                if wide {
                    Text(L.homeSearchPrompt).font(Theme.body(14))
                    Spacer(minLength: 0)
                }
            }
            .foregroundStyle(wide ? Theme.textSecondary : Theme.text)
            .padding(.horizontal, wide ? 16 : 0)
            .frame(width: wide ? Theme.s(260) : 44, height: 44)
            .glassCapsule()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L.tabSearch)
    }
}

/// Ana sayfanın üst köşesindeki takvim ve profil düğmeleri (cam daireler).
struct HomeTopButtons: View {
    var glass: Bool
    @Environment(ProfileStore.self) private var profiles

    var body: some View {
        HStack(spacing: 10) {
            NewsBellButton(glass: glass)
            NavigationLink(value: LibraryRoute.calendar) {
                Image(systemName: "calendar")
                    .font(.system(size: Theme.s(17), weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .frame(width: 44, height: 44)
                    .modifier(GlassCircle(enabled: glass))
            }
            .accessibilityLabel(L.calendar)
            NavigationLink { ProfilesView() } label: {
                ProfileAvatar(profile: profiles.active, size: 32)
                    .frame(width: 44, height: 44)
                    .modifier(GlassCircle(enabled: glass))
            }
            .accessibilityLabel(L.profiles)
        }
        .buttonStyle(.plain)
    }
}

/// Ana sayfa üstündeki zil: okunmamış haber sayısı rozetli.
struct NewsBellButton: View {
    let glass: Bool
    var news = NewsStore.shared

    var body: some View {
        NavigationLink(value: LibraryRoute.news) {
            Image(systemName: news.unread > 0 ? "bell.badge" : "bell")
                .font(.system(size: Theme.s(17), weight: .semibold))
                .foregroundStyle(Theme.text)
                .frame(width: 44, height: 44)
                .modifier(GlassCircle(enabled: glass))
                .overlay(alignment: .topTrailing) {
                    if news.unread > 0 {
                        Text(news.unread > 9 ? "9+" : "\(news.unread)")
                            .font(Theme.mono(10).weight(.bold))
                            .foregroundStyle(Theme.onAccent)
                            .padding(.horizontal, 4)
                            .frame(minWidth: 17, minHeight: 17)
                            .background(Theme.accent, in: Capsule())
                            .offset(x: 3, y: -3)
                    }
                }
        }
        .accessibilityLabel(news.unread > 0 ? "\(L.newsTitle), \(L.newsUnread(news.unread))" : L.newsTitle)
    }
}

private struct GlassCircle: ViewModifier {
    let enabled: Bool

    func body(content: Content) -> some View {
        if enabled {
            content.glassCapsule()
        } else {
            content.background(Theme.tile, in: Circle()).overlay(GlassBorder(radius: 21))
        }
    }
}
