import SwiftUI

@MainActor
@Observable
final class DetailModel {
    var detail: TMDBDetail?
    var error: String?
    var season: Int = 1
    var episodes: [TMDBEpisode] = []
    var loadingEpisodes = false
    var providers: [TMDBProvider] = []
    /// Ad kuralıyla ad ve öneriler (7.5).
    var title: String?
    var recommendations: [MediaRef] = []

    /// Kütüphaneye ve kaynaklara giden kayıt: ad kuralıyla.
    func full(_ d: TMDBDetail, _ type: MediaType) -> MediaRef {
        var ref = d.ref(type)
        if let title { ref.title = title }
        return ref
    }

    func load(_ ref: MediaRef, store: LibraryStore) async {
        do {
            let d = try await TMDBClient.shared.detail(ref.type, ref.tmdbId)
            title = await TMDBClient.shared.displayTitle(d, ref.type)
            detail = d
            error = nil
            store.updateRef(full(d, ref.type))
            recommendations = await TMDBClient.shared.names(d.recommendations?.results ?? [], fallback: ref.type)
            providers = (try? await TMDBClient.shared.providers(ref.type, ref.tmdbId)) ?? []
            if ref.type == .tv {
                let aired = NextEpisode.aired(seasons: d.regularSeasons, last: d.lastEpisodeToAir)
                let next = NextEpisode.target(aired: aired, watched: store.watchedEpisodes(ref.tmdbId))
                season = next?.season ?? d.regularSeasons.first?.seasonNumber ?? 1
                await loadSeason(ref.tmdbId, season)
            }
        } catch {
            self.error = errorText(error)
        }
    }

    func loadSeason(_ tvId: Int, _ number: Int) async {
        season = number
        loadingEpisodes = true
        defer { loadingEpisodes = false }
        episodes = (try? await TMDBClient.shared.season(tvId, number).episodes) ?? []
    }

    func aired() -> [EpisodeRef] {
        guard let d = detail else { return [] }
        return NextEpisode.aired(seasons: d.regularSeasons, last: d.lastEpisodeToAir)
    }
}

struct DetailView: View {
    let ref: MediaRef
    /// Okunur genişlik: iPad'de 860; Mac'te (13 inç) ekranı dolduran geniş sütun; iPhone'da tam genişlik.
    private var readableWidth: CGFloat {
        if Platform.isMac { return 1240 }
        return sizeClass == .regular ? 860 : .infinity
    }
    /// Geniş ekranda (iPad, Mac) daha ferah düzen: geniş kenar boşluğu ve bölüm aralığı.
    /// Mac'te pencere daralınca boyut sınıfı compact gelebilir: Mac her zaman geniş düzen (tasarım C).
    private var wide: Bool { Platform.isMac || sizeClass == .regular }
    private var side: CGFloat { wide ? Theme.s(32) : Theme.gutter }
    /// Kaydırma alanının boyutu: üst görselin yüksekliği buna göre (görsel 16:9 oranında, kırpılmadan).
    @State private var viewport: CGSize = .zero
    @Environment(LibraryStore.self) private var store
    @Environment(\.openURL) private var openURL
    @State private var model = DetailModel()
    @Environment(\.horizontalSizeClass) private var sizeClass
    var downloads = DownloadStore.shared
    @State private var confirmSeason = false
    @State private var notice: String?
    /// Tarih seçilerek izlendi işaretlenecek: film ya da bölüm(ler).
    @State private var dating: WatchDateTarget?
    /// Rastgele bölüm: sayfa her göründüğünde yeniden seçilir; son açılan üst üste gelmez.
    @State private var randomEpisode: EpisodeRef?
    @State private var lastRandom: EpisodeRef?
    @AppStorage(SettingsKeys.sourceAutoPick) private var sourceAutoPick = true
    /// Sağ panel (tasarım C): kaynaklar sekmesi açık mı ve hangi bölümün kaynakları.
    @State private var panelShowsSources = false
    /// Geniş ekranda alt sekme (tasarım C).
    /// Seçili alt sekme; seçilmediyse iPhone'da dizide Bölümler, başka durumda Oyuncular (`currentTab`).
    @State private var lowerTab: DetailLowerTab?
    @State private var panelRoute: SourcesRoute?

    var body: some View {
        ScrollView {
            if let d = model.detail {
                content(d)
            } else if let error = model.error {
                MessageView(text: error) { Task { await model.load(ref, store: store) } }
                    .padding(.top, 80)
            } else {
                ProgressView().tint(Theme.accent).padding(.top, 120).frame(maxWidth: .infinity)
            }
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { viewport = $0 }
        // Stremio gibi (3.30): yapımın görseli sayfanın sabit zemini, içerik üstünde kayar.
        .background(BackdropBackground(path: model.detail?.backdropPath ?? ref.backdropPath))
        // Geniş ekranda ad sol sütunda; üstte ikinci kez yazılmaz.
        .navigationTitle(wide ? "" : (model.detail?.displayTitle ?? ref.title))
        .navigationBarTitleDisplayMode(.inline)
        .task { if model.detail == nil { await model.load(ref, store: store) } }
        .onAppear { rollRandomEpisode() }
        .onChange(of: model.aired().count) { _, _ in rollRandomEpisode() }
        .alert(notice ?? "", isPresented: Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })) {
            Button(L.ok, role: .cancel) {}
        }
        .sheet(item: $dating) { target in
            WatchDateSheet(title: target.title) { date in
                apply(target, at: date)
            }
            .presentationDetents([.medium])
        }
    }

    private func apply(_ target: WatchDateTarget, at date: Date) {
        guard let d = model.detail else { return }
        let full = d.ref(ref.type)
        if target.episodes.isEmpty {
            store.setWatched(full, watched: true, imdbId: d.imdb, at: date)
        } else {
            store.markEpisodes(full, target.episodes, imdbId: d.imdb, at: date)
            store.refreshSeriesStatus(full, aired: model.aired())
        }
    }

    /// Bu bölüme kadar (dahil) yayınlanmış bütün bölümler.
    private func upTo(_ e: TMDBEpisode) -> [EpisodeRef] {
        let target = EpisodeRef(season: e.seasonNumber, episode: e.episodeNumber)
        return model.aired().filter { $0 <= target }
    }

    private func seasonEpisodes(_ season: Int) -> [EpisodeRef] {
        model.aired().filter { $0.season == season }
    }

    /// Sezonda yayınlanmış ve henüz indirilmemiş bölümler.
    private var seasonToDownload: [TMDBEpisode] {
        model.episodes.filter { e in
            e.hasAired && (downloads.item(ref, season: e.seasonNumber, episode: e.episodeNumber).map { $0.state == .failed } ?? true)
        }
    }

    private func downloadSeason(_ d: TMDBDetail, _ full: MediaRef, onlyUnwatched: Bool) {
        guard let imdb = d.imdb, !imdb.isEmpty else { return }
        let episodes = model.episodes
        let skip = onlyUnwatched ? store.watchedEpisodes(ref.tmdbId) : []
        Task {
            let result = await downloads.enqueueSeason(ref: full, imdbId: imdb, episodes: episodes, addons: store.addons, skip: skip)
            notice = result.added + result.missing == 0 ? L.downloadSeasonNothing : L.downloadSeasonDone(result.added, result.missing)
        }
    }

    @ViewBuilder
    private func content(_ d: TMDBDetail) -> some View {
        let full = model.full(d, ref.type)
        if wide {
            wideContent(d, full)
        } else {
            // Tasarım C iPhone'da (3.35): görsel zeminde ad, kısa bilgi ve küçük düğmeler; altında sekmeler (Bölümler, Oyuncular,
            // Seri, Benzerleri, Ekstralar), seçilenin içeriği. Bölüme dokununca kaynaklar sayfası açılır.
            VStack(alignment: .leading, spacing: 22) {
                Color.clear.frame(height: topSpace)
                wideInfo(d, full).padding(.horizontal, side)
                ScrollView(.horizontal, showsIndicators: false) {
                    lowerTabBar.padding(.horizontal, side)
                }
                lowerContent(d, full)
            }
            .padding(.bottom, 32)
        }
    }

    /// Tasarım C (Mac/iPad, 3.32.2): ilk ekran sabit — solda ad, bilgi, kısa özet ve küçük düğmeler, altta bölüm sekmeleri
    /// (Oyuncular, Benzerleri, Ödüller, Ekstralar); sağda pencere boyu cam panel. Seçili sekmenin içeriği ilk ekranın altında.
    @ViewBuilder
    private func wideContent(_ d: TMDBDetail, _ full: MediaRef) -> some View {
        VStack(alignment: .leading, spacing: Theme.s(28)) {
            HStack(alignment: .top, spacing: Theme.s(32)) {
                VStack(alignment: .leading, spacing: 0) {
                    Spacer(minLength: Theme.s(24))
                    wideInfo(d, full)
                    Spacer(minLength: Theme.s(24))
                    lowerTabBar
                }
                .frame(width: infoWidth, height: panelHeight, alignment: .leading)
                sidePanel(d, full).frame(width: episodesPanelWidth, height: panelHeight)
            }
            .padding(.horizontal, side)
            .padding(.top, Theme.s(16))
            lowerContent(d, full)
        }
        .padding(.bottom, 32)
    }

    /// Sol sütunun genişliği: pencereden kenar boşlukları, panel ve aralık düşülür (taşmaz).
    private var infoWidth: CGFloat {
        let width = viewport.width > 0 ? viewport.width : 1100
        guard wide else { return max(200, width - side * 2) }
        return max(Theme.s(240), width - side * 2 - episodesPanelWidth - Theme.s(32))
    }

    /// Sol sütun: logo ya da ad, bilgi satırı, rozetler, en çok 4 satır özet, küçük düğmeler, platformlar.
    @ViewBuilder
    private func wideInfo(_ d: TMDBDetail, _ full: MediaRef) -> some View {
        VStack(alignment: .leading, spacing: Theme.s(14)) {
            TitleLogo(path: d.logoPath, title: full.title, font: Theme.title(44), height: Theme.s(110), maxWidth: min(Theme.s(420), infoWidth))
            Text(meta(d)).font(Theme.mono(13)).foregroundStyle(Theme.text.opacity(0.8)).lineLimit(1)
            let badges = SeriesBadges.of(d)
            if ref.type == .tv && !badges.isEmpty {
                HStack(spacing: 8) {
                    ForEach(badges.prefix(2), id: \.self) { badge in
                        Text(badge)
                            .font(Theme.mono(11).weight(.semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Theme.accent.opacity(0.18), in: RoundedRectangle(cornerRadius: 6))
                            .foregroundStyle(Theme.accent)
                    }
                }
            }
            if store.isHidden(full) {
                Label(L.hiddenNotice, systemImage: "eye.slash").font(Theme.body(13)).foregroundStyle(Theme.textSecondary)
            }
            if let overview = d.overview, !overview.isEmpty {
                Text(overview)
                    .font(Theme.body(16))
                    .lineSpacing(4)
                    .foregroundStyle(Theme.text.opacity(0.85))
                    .lineLimit(4)
            }
            wideActions(d, full).padding(.top, 6)
            if !model.providers.isEmpty { providerRow }
        }
        .frame(maxWidth: min(Theme.s(560), infoWidth), alignment: .leading)
    }

    /// Küçük düğmeler: turuncu oynat (içeriğe göre genişlik), durum hapı, listeye ekle, "…" menüsü (fragman, kaynak seç,
    /// rastgele bölüm, tarihli izledim, sabitle, ilgilenmiyorum).
    @ViewBuilder
    private func wideActions(_ d: TMDBDetail, _ full: MediaRef) -> some View {
        HStack(spacing: 10) {
            if let route = playRoute(d, full) {
                NavigationLink(value: route) {
                    Label(playLabel(route), systemImage: "play.fill")
                        .font(Theme.body(16).weight(.semibold))
                        .lineLimit(1)
                        .padding(.horizontal, Theme.s(22))
                        .frame(height: Theme.s(46))
                        .background(Theme.accent, in: Capsule())
                        .foregroundStyle(Theme.onAccent)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("detail.play")
            }
            Menu {
                ForEach(TitleStatus.allCases) { status in
                    Button { store.setStatus(full, status, imdbId: d.imdb) } label: {
                        if store.status(full) == status { Label(status.label, systemImage: "checkmark") } else { Text(status.label) }
                    }
                }
                if store.status(full) != nil {
                    Button(L.removeStatus, role: .destructive) { store.setStatus(full, nil) }
                }
            } label: {
                // iPhone'da dar: durum simge dairesi (seçiliyse dolu, turuncu).
                Group {
                    if wide {
                        Text(store.status(full)?.label ?? L.status)
                            .font(Theme.body(15))
                            .lineLimit(1)
                            .padding(.horizontal, Theme.s(18))
                    } else {
                        Image(systemName: store.status(full) == nil ? "bookmark" : "bookmark.fill")
                            .font(.system(size: Theme.s(17), weight: .semibold))
                            .foregroundStyle(store.status(full) == nil ? Theme.text : Theme.accent)
                            .frame(width: Theme.s(46))
                    }
                }
                .frame(height: Theme.s(46))
                .background(Theme.glassHigh, in: Capsule())
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
                .foregroundStyle(Theme.text)
            }
            .accessibilityLabel(store.status(full)?.label ?? L.status)
            AddToListMenu(ref: full)
                .frame(width: Theme.s(46), height: Theme.s(46))
                .background(Theme.glassHigh, in: Circle())
                .overlay(Circle().strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
                .accessibilityLabel(L.listAdd)
            Menu {
                if let trailer = d.trailerURL {
                    Button { openURL(trailer) } label: { Label(L.trailer, systemImage: "play.rectangle") }
                }
                if ref.type == .tv {
                    Button { panelShowsSources = true } label: { Label(L.chooseSource, systemImage: "list.bullet") }
                    if let random = randomEpisode {
                        Button {
                            lastRandom = random
                            panelRoute = SourcesRoute(ref: full, imdbId: d.imdb, season: random.season, episode: random.episode)
                            panelShowsSources = true
                        } label: { Label(L.randomEpisode, systemImage: "shuffle") }
                    }
                } else {
                    let watched = store.isMovieWatched(ref.tmdbId)
                    Button { store.setWatched(full, watched: !watched, imdbId: d.imdb) } label: {
                        Label(watched ? L.markUnwatched : L.markWatched, systemImage: watched ? "checkmark.circle.fill" : "checkmark.circle")
                    }
                    Button { dating = WatchDateTarget(title: model.title ?? d.displayTitle, episodes: []) } label: {
                        Label(L.markWatchedOnDate, systemImage: "calendar")
                    }
                }
                Button { store.togglePin(full) } label: {
                    if store.isPinned(full) { Label(L.unpinFromHome, systemImage: "pin.slash") } else { Label(L.pinToHome, systemImage: "pin") }
                }
                Button { store.setHidden(full, !store.isHidden(full)) } label: {
                    if store.isHidden(full) { Label(L.unhide, systemImage: "eye") } else { Label(L.notInterested, systemImage: "eye.slash") }
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: Theme.s(17), weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .frame(width: Theme.s(46), height: Theme.s(46))
                    .background(Theme.glassHigh, in: Circle())
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
            }
            .accessibilityLabel(L.more)
        }
    }

    /// "S02B05 oynat", kaldığı yerden "Devam et", filmde "Oynat".
    private func playLabel(_ route: SourcesRoute) -> String {
        if route.startMs > 0 { return L.resume }
        if let s = route.season, let e = route.episode { return L.playEpisodeCode(episodeCode(s, e)) }
        return L.play
    }

    /// Filmde seri varsa "Seri" sekmesi de görünür (kullanıcı isteği, 3.33).
    /// iPhone'da dizide "Bölümler" de sekme (geniş ekranda bölümler sağ panelde).
    private var lowerTabs: [DetailLowerTab] {
        DetailLowerTab.allCases.filter { tab in
            switch tab {
            case .episodes: return !wide && ref.type == .tv
            case .series: return model.detail?.belongsToCollection != nil
            default: return true
            }
        }
    }

    private var currentTab: DetailLowerTab {
        if let lowerTab, lowerTabs.contains(lowerTab) { return lowerTab }
        return lowerTabs.first ?? .cast
    }

    /// Alt sekmeler: Oyuncular, Seri, Benzerleri, Ekstralar (taslaktaki gibi; seçili olanın içeriği aşağıda).
    private var lowerTabBar: some View {
        HStack(spacing: Theme.s(26)) {
            ForEach(lowerTabs) { tab in
                Button { lowerTab = tab } label: {
                    VStack(spacing: 6) {
                        Text(tab.label)
                            .font(Theme.body(15).weight(currentTab == tab ? .semibold : .regular))
                            .foregroundStyle(currentTab == tab ? Theme.text : Theme.textSecondary)
                        Capsule().fill(currentTab == tab ? Theme.accent : Color.clear).frame(height: 2)
                    }
                    .fixedSize()
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private func lowerContent(_ d: TMDBDetail, _ full: MediaRef) -> some View {
        switch currentTab {
        case .episodes:
            seasons(d, full).padding(.horizontal, side)
        case .cast:
            cast(d)
        case .series:
            if let collection = d.belongsToCollection {
                SeriesSection(collectionId: collection.id, currentId: ref.tmdbId)
                    .frame(maxWidth: readableWidth, alignment: .leading)
                    .padding(.horizontal, side)
            }
        case .similar:
            MediaRow(title: L.recommendations, items: model.recommendations, gutter: side)
        case .extras:
            VStack(alignment: .leading, spacing: 20) {
                TrueStorySection(detail: d, type: ref.type)
                ExtrasSection(detail: d)
                SoundtrackSection(detail: d, type: ref.type, title: d.displayTitle)
            }
            .frame(maxWidth: readableWidth, alignment: .leading)
            .padding(.horizontal, side)
        }
    }

    /// Ad, bilgi satırı, rozetler, eylemler, platformlar ve özet (Stremio'daki bilgi sütunu).
    @ViewBuilder
    private func info(_ d: TMDBDetail, _ full: MediaRef) -> some View {
        VStack(alignment: .leading, spacing: wide ? Theme.s(16) : 12) {
            TitleLogo(path: d.logoPath, title: full.title, font: Theme.title(30), height: wide ? Theme.s(96) : 80)
            Text(meta(d)).font(Theme.mono(12)).foregroundStyle(Theme.text.opacity(0.8))
            let badges = SeriesBadges.of(d)
            if ref.type == .tv && !badges.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(badges, id: \.self) { badge in
                            Text(badge)
                                .font(Theme.mono(11).weight(.semibold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Theme.accent.opacity(0.18), in: RoundedRectangle(cornerRadius: 6))
                                .foregroundStyle(Theme.accent)
                        }
                    }
                }
            }
            if store.isHidden(full) {
                Label(L.hiddenNotice, systemImage: "eye.slash").font(Theme.body(13)).foregroundStyle(Theme.textSecondary)
            }
            if let tagline = d.tagline, !tagline.isEmpty {
                Text(tagline).font(Theme.body(15)).italic().foregroundStyle(Theme.textSecondary)
            }
            if let overview = d.overview, !overview.isEmpty {
                Text(overview)
                    .font(Theme.body(16))
                    .lineSpacing(wide ? 4 : 3)
                    .foregroundStyle(Theme.text.opacity(0.92))
                    .fixedSize(horizontal: false, vertical: true)
            }
            actions(d, full)
                .frame(maxWidth: wide ? Theme.s(560) : .infinity, alignment: .leading)
                .padding(.top, 4)
            if !model.providers.isEmpty { providerRow }
        }
    }

    /// Sağ panelin yüksekliği: ilk ekranı doldurur.
    private var panelHeight: CGFloat {
        let height = viewport.height > 0 ? viewport.height : 800
        return max(Theme.s(420), height - Theme.s(32))
    }

    /// Sağ panel (Mac/iPad): dizide Bölümler / Kaynaklar sekmeleri, filmde yalnız kaynaklar. Bölüme dokununca kaynakları
    /// aynı panelde açılır (oynatmak için sayfadan çıkılmaz).
    @ViewBuilder
    private func sidePanel(_ d: TMDBDetail, _ full: MediaRef) -> some View {
        let sources = panelRoute ?? playRoute(d, full)?.manual
        VStack(alignment: .leading, spacing: 12) {
            if ref.type == .tv {
                HStack(spacing: 6) {
                    panelTab(L.detailEpisodesTab, selected: !panelShowsSources) { panelShowsSources = false }
                    panelTab(sources.flatMap { r in r.season.flatMap { s in r.episode.map { "\(L.detailSourcesTab) · \(episodeCode(s, $0))" } } } ?? L.detailSourcesTab,
                             selected: panelShowsSources) { panelShowsSources = true }
                }
                .padding(4)
                .background(Theme.glass, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            } else {
                Text(L.detailSourcesTab).font(Theme.title(18)).foregroundStyle(Theme.text).padding(.horizontal, 4)
            }
            if ref.type == .tv && !panelShowsSources {
                ScrollView {
                    episodesContent(d, full) { route in
                        panelRoute = route
                        panelShowsSources = true
                    }
                }
                .scrollIndicators(.hidden)
            } else if let sources {
                SourcesView(route: sources, embedded: true)
                    .id("\(sources.season ?? 0)x\(sources.episode ?? 0)")
            } else {
                Text(L.noImdb).font(Theme.body(14)).foregroundStyle(Theme.textSecondary)
                Spacer()
            }
        }
        .padding(Theme.s(14))
        .background(Color.black.opacity(0.35), in: RoundedRectangle(cornerRadius: Theme.s(24), style: .continuous))
        .glassCard(radius: Theme.s(24))
    }

    private func panelTab(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(Theme.body(14).weight(selected ? .semibold : .regular))
                .foregroundStyle(selected ? Theme.text : Theme.textSecondary)
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(selected ? Theme.glassHigh : Color.clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    /// Görselin açık kalan payı: iPhone'da 200, geniş ekranda pencerenin yaklaşık üçte biri.
    private var topSpace: CGFloat {
        guard wide else { return 200 }
        let height = viewport.height > 0 ? viewport.height : 800
        return max(Theme.s(180), height * 0.34)
    }

    /// Sezon ve bölümler paneli (geniş ekran): pencerenin %42'sini geçmez.
    private var episodesPanelWidth: CGFloat {
        let width = viewport.width > 0 ? viewport.width : 1100
        return min(Theme.s(440), width * 0.4)
    }

    private func meta(_ d: TMDBDetail) -> String {
        var parts: [String] = []
        if let y = d.year { parts.append(String(y)) }
        if let g = d.genres?.prefix(3).map(\.name), !g.isEmpty { parts.append(g.joined(separator: ", ")) }
        if let m = d.minutes, m > 0 { parts.append(durationText(minutes: m)) }
        if ref.type == .tv { parts.append("\(d.regularSeasons.count) \(L.seasons.lowercased())") }
        return parts.joined(separator: " · ")
    }

    @ViewBuilder
    private func actions(_ d: TMDBDetail, _ full: MediaRef) -> some View {
        VStack(spacing: 12) {
            // Üst satır: Oynat ve Durum, eşit genişlikte; yazılar kesilmez.
            HStack(spacing: 10) {
                if let route = playRoute(d, full) {
                    NavigationLink(value: route) {
                        Label(route.startMs > 0 ? L.resume : L.play, systemImage: "play.fill")
                            .font(Theme.body(16).weight(.semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(Theme.accent, in: Capsule())
                            .foregroundStyle(Theme.onAccent)
                    }
                }
                Menu {
                    ForEach(TitleStatus.allCases) { s in
                        Button {
                            store.setStatus(full, s, imdbId: d.imdb)
                        } label: {
                            if store.status(full) == s { Label(s.label, systemImage: "checkmark") } else { Text(s.label) }
                        }
                    }
                    if store.status(full) != nil {
                        Button(L.removeStatus, role: .destructive) { store.setStatus(full, nil) }
                    }
                } label: {
                    Label(store.status(full)?.label ?? L.status, systemImage: store.status(full) == nil ? "plus" : "bookmark.fill")
                        .font(Theme.body(15))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(Theme.glassHigh, in: Capsule())
                        .foregroundStyle(Theme.text)
                }
            }
            HStack(spacing: 24) {
                // Kaynak seç: Oynat kurallara göre kendiliğinden seçer; bu, aynı yeri listeyle açar (Aşama 7.1).
                if sourceAutoPick, let manual = playRoute(d, full)?.manual {
                    NavigationLink(value: manual) {
                        Label(L.chooseSource, systemImage: "list.bullet")
                            .font(Theme.body(14))
                            .foregroundStyle(Theme.accent)
                    }
                }
                // Rastgele bölüm: her dönüşte yeni bir bölüm seçilir (onAppear).
                if ref.type == .tv, let random = randomEpisode {
                    NavigationLink(value: SourcesRoute(ref: full, imdbId: d.imdb, season: random.season, episode: random.episode)) {
                        Label(L.randomEpisode, systemImage: "shuffle")
                            .font(Theme.body(14))
                            .foregroundStyle(Theme.accent)
                    }
                    .simultaneousGesture(TapGesture().onEnded { lastRandom = random })
                }
            }
            // Alt satır: yazılı simgeler, eşit aralıklı.
            HStack(spacing: 0) {
                if let trailer = d.trailerURL {
                    Button { openURL(trailer) } label: { ActionIcon(icon: "play.rectangle", title: L.trailer) }
                        .buttonStyle(.plain)
                }
                if ref.type == .movie {
                    let watched = store.isMovieWatched(ref.tmdbId)
                    Button {
                        store.setWatched(full, watched: !watched, imdbId: d.imdb)
                    } label: {
                        ActionIcon(icon: watched ? "checkmark.circle.fill" : "checkmark.circle", title: L.watched, active: watched)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(watched ? L.markUnwatched : L.markWatched)
                    .contextMenu {
                        Button { dating = WatchDateTarget(title: model.title ?? d.displayTitle, episodes: []) } label: {
                            Label(L.markWatchedOnDate, systemImage: "calendar")
                        }
                    }
                }
                AddToListMenu(ref: full, caption: L.listAdd)
                Menu {
                    if ref.type == .movie {
                        Button { dating = WatchDateTarget(title: model.title ?? d.displayTitle, episodes: []) } label: {
                            Label(L.markWatchedOnDate, systemImage: "calendar")
                        }
                    }
                    Button { store.togglePin(full) } label: {
                        if store.isPinned(full) {
                            Label(L.unpinFromHome, systemImage: "pin.slash")
                        } else {
                            Label(L.pinToHome, systemImage: "pin")
                        }
                    }
                    Button {
                        store.setHidden(full, !store.isHidden(full))
                    } label: {
                        if store.isHidden(full) {
                            Label(L.unhide, systemImage: "eye")
                        } else {
                            Label(L.notInterested, systemImage: "eye.slash")
                        }
                    }
                } label: {
                    ActionIcon(icon: "ellipsis.circle", title: L.more)
                }
                .accessibilityLabel(L.more)
            }
        }
    }

    /// Nerede izlenir: Türkiye'deki platform logoları (veri JustWatch'tan, TMDB üzerinden).
    private var providerRow: some View {
        VStack(alignment: .leading, spacing: 6) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(model.providers) { p in
                        RemoteImage(url: TMDBImage.logo(p.logoPath)) { image in
                            image.resizable().aspectRatio(contentMode: .fit)
                        } placeholder: {
                            Theme.surfaceHigh
                        }
                        .frame(width: 36, height: 36)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .accessibilityLabel(p.providerName)
                    }
                }
            }
            Text(L.providersCredit).font(Theme.body(11)).foregroundStyle(Theme.textSecondary)
        }
    }

    private func rollRandomEpisode() {
        guard ref.type == .tv else { return }
        randomEpisode = RandomEpisode.pick(aired: model.aired(), watched: store.watchedEpisodes(ref.tmdbId), avoid: lastRandom)
    }

    /// Film: kaldığı yerden ya da baştan. Dizi: yarım bölüm varsa o, yoksa sıradaki bölüm.
    private func playRoute(_ d: TMDBDetail, _ full: MediaRef) -> SourcesRoute? {
        if ref.type == .movie {
            let p = store.progress(full, season: nil, episode: nil)
            let start = (p.map { $0.fraction < 0.95 } ?? false) ? (p?.positionMs ?? 0) : 0
            return SourcesRoute(ref: full, imdbId: d.imdb, season: nil, episode: nil, startMs: start, auto: true)
        }
        if let resume = store.resumeItems().first(where: { $0.ref.tmdbId == ref.tmdbId && $0.ref.type == .tv }),
           let s = resume.season, let e = resume.episode {
            return SourcesRoute(ref: full, imdbId: d.imdb, season: s, episode: e, startMs: resume.positionMs, auto: true)
        }
        let aired = model.aired()
        guard let next = NextEpisode.target(aired: aired, watched: store.watchedEpisodes(ref.tmdbId)) else { return nil }
        return SourcesRoute(ref: full, imdbId: d.imdb, season: next.season, episode: next.episode, auto: true)
    }

    /// Sezon ve bölümler: cam panel; üstte sezon seçici (Stremio gibi açılır menü), sezon işaretleme ve indirme.
    private func seasons(_ d: TMDBDetail, _ full: MediaRef) -> some View {
        episodesContent(d, full, onSelect: nil)
            .padding(Theme.s(16))
            .glassCard(radius: Theme.s(22))
    }

    /// Sezon seçici, sezon işaretleme/indirme ve bölümler. `onSelect` verilirse (sağ panel) bölüme dokununca kaynaklar
    /// aynı panelde açılır; yoksa kaynaklar sayfası.
    @ViewBuilder
    private func episodesContent(_ d: TMDBDetail, _ full: MediaRef, onSelect: ((SourcesRoute) -> Void)?) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Menu {
                    ForEach(d.regularSeasons) { s in
                        Button {
                            Task { await model.loadSeason(ref.tmdbId, s.seasonNumber) }
                        } label: {
                            if model.season == s.seasonNumber {
                                Label(L.season(s.seasonNumber), systemImage: "checkmark")
                            } else {
                                Text(L.season(s.seasonNumber))
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Text(L.season(model.season)).font(Theme.title(20))
                        Image(systemName: "chevron.down").font(.system(size: Theme.s(12), weight: .semibold))
                    }
                    .foregroundStyle(Theme.text)
                }
                Spacer(minLength: 0)
                Text(L.episodesCount(model.episodes.count)).font(Theme.mono(11)).foregroundStyle(Theme.textSecondary)
            }
            HStack(spacing: 8) {
                let seasonAired = seasonEpisodes(model.season)
                if !seasonAired.isEmpty {
                    let watchedAll = seasonAired.allSatisfy { store.watchedEpisodes(ref.tmdbId).contains($0) }
                    Menu {
                        if watchedAll {
                            Button(role: .destructive) { store.unmarkSeason(full, season: model.season) } label: {
                                Label(L.unmarkSeason, systemImage: "xmark.circle")
                            }
                        } else {
                            Button {
                                store.markEpisodes(full, seasonAired, imdbId: d.imdb, at: Date())
                                store.refreshSeriesStatus(full, aired: model.aired())
                            } label: { Label(L.markSeason, systemImage: "checkmark.circle") }
                            Button {
                                dating = WatchDateTarget(title: L.season(model.season), episodes: seasonAired)
                            } label: { Label(L.markWatchedOnDate, systemImage: "calendar") }
                        }
                    } label: {
                        Label(watchedAll ? L.seasonWatched : L.markSeason, systemImage: watchedAll ? "checkmark.circle.fill" : "checkmark.circle")
                            .font(Theme.body(13).weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Theme.glassHigh, in: Capsule())
                            .foregroundStyle(watchedAll ? Theme.accent : Theme.text)
                    }
                }
                if let job = downloads.seasonJob {
                    ProgressView().tint(Theme.accent)
                    Text(L.downloadSeasonProgress(job.done, job.total)).font(Theme.body(12)).foregroundStyle(Theme.textSecondary)
                } else if !model.loadingEpisodes, d.imdb?.isEmpty == false, !seasonToDownload.isEmpty {
                    Button { confirmSeason = true } label: {
                        Label(L.downloadSeason, systemImage: "arrow.down.circle")
                            .font(Theme.body(13).weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Theme.glassHigh, in: Capsule())
                            .foregroundStyle(Theme.text)
                    }
                    .buttonStyle(.plain)
                    .confirmationDialog(L.downloadSeasonConfirm(model.season, seasonToDownload.count), isPresented: $confirmSeason, titleVisibility: .visible) {
                        Button(L.downloadSeasonCount(seasonToDownload.count)) { downloadSeason(d, full, onlyUnwatched: false) }
                        // İzlenen bölümler hariç (yalnız izlenmemişler).
                        let unwatched = seasonToDownload.filter { !store.watchedEpisodes(ref.tmdbId).contains(EpisodeRef(season: $0.seasonNumber, episode: $0.episodeNumber)) }.count
                        if unwatched > 0 && unwatched < seasonToDownload.count {
                            Button(L.downloadUnwatchedCount(unwatched)) { downloadSeason(d, full, onlyUnwatched: true) }
                        }
                        Button(L.cancel, role: .cancel) {}
                    }
                }
            }
            if model.loadingEpisodes {
                ProgressView().tint(Theme.accent).frame(maxWidth: .infinity).padding()
            }
            let watched = store.watchedEpisodes(ref.tmdbId)
            let next = playRoute(d, full).flatMap { r in r.season.flatMap { s in r.episode.map { EpisodeRef(season: s, episode: $0) } } }
            LazyVStack(spacing: 6) {
                ForEach(model.episodes) { e in
                    EpisodeRow(
                        episode: e,
                        watched: watched.contains(EpisodeRef(season: e.seasonNumber, episode: e.episodeNumber)),
                        downloaded: downloads.item(full, season: e.seasonNumber, episode: e.episodeNumber)?.state == .done,
                        route: SourcesRoute(ref: full, imdbId: d.imdb, season: e.seasonNumber, episode: e.episodeNumber, episodeTitle: e.name),
                        isNext: next == EpisodeRef(season: e.seasonNumber, episode: e.episodeNumber),
                        onSelect: onSelect,
                        onToggle: { isWatched in
                            store.setWatched(full, season: e.seasonNumber, episode: e.episodeNumber, watched: !isWatched, imdbId: d.imdb)
                            store.refreshSeriesStatus(full, aired: model.aired())
                        }
                    )
                    .contextMenu {
                        if e.hasAired {
                            Button {
                                store.markEpisodes(full, upTo(e), imdbId: d.imdb, at: Date())
                                store.refreshSeriesStatus(full, aired: model.aired())
                            } label: { Label(L.markUpTo, systemImage: "checkmark.circle.badge.questionmark") }
                            Button {
                                dating = WatchDateTarget(title: episodeCode(e.seasonNumber, e.episodeNumber),
                                                         episodes: [EpisodeRef(season: e.seasonNumber, episode: e.episodeNumber)])
                            } label: { Label(L.markWatchedOnDate, systemImage: "calendar") }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func cast(_ d: TMDBDetail) -> some View {
        // Yönetmenler önce (takip için kişi sayfası), sonra oyuncular.
        let directors = (d.credits?.crew ?? []).filter { $0.job == "Director" }.prefix(2).map {
            TMDBCastMember(id: $0.id, name: $0.name, character: L.departmentDirecting, profilePath: $0.profilePath)
        }
        let actors = (d.credits?.cast ?? []).filter { a in !directors.contains { $0.id == a.id } }
        let people = Array((directors + actors).prefix(16))
        if !people.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(text: L.cast, inset: false).padding(.horizontal, side)
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: Theme.s(12)) {
                        ForEach(people) { person in
                            NavigationLink(value: PersonRoute(id: person.id)) {
                            VStack(spacing: 6) {
                                RemoteImage(url: TMDBImage.profile(person.profilePath)) { image in
                                    image.resizable().aspectRatio(contentMode: .fill)
                                } placeholder: {
                                    Theme.surfaceHigh
                                }
                                .frame(width: PosterSize.mac(72), height: PosterSize.mac(72))
                                .clipShape(Circle())
                                Text(person.name).font(Theme.body(12)).foregroundStyle(Theme.text).lineLimit(2).multilineTextAlignment(.center)
                                if let role = person.character, !role.isEmpty {
                                    Text(role).font(Theme.body(11)).foregroundStyle(Theme.textSecondary).lineLimit(1)
                                }
                            }
                            .frame(width: PosterSize.mac(88))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, side)
                }
            }
        }
    }
}

/// Bölüm satırı (Stremio gibi): geniş kare, kod ve süre, ad, kısa özet; dokununca kaynaklar, sağdaki işaretle izlendi.
struct EpisodeRow: View {
    let episode: TMDBEpisode
    let watched: Bool
    var downloaded = false
    let route: SourcesRoute
    /// Sıradaki bölüm: turuncu vurgulu, "SIRADAKİ".
    var isNext = false
    var onSelect: ((SourcesRoute) -> Void)? = nil
    let onToggle: (Bool) -> Void

    private var stillWidth: CGFloat { PosterSize.mac(136) }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Group {
                if let onSelect {
                    Button { onSelect(route) } label: { rowContent }
                } else {
                    NavigationLink(value: route) { rowContent }
                }
            }
            .buttonStyle(.plain)
            .disabled(!episode.hasAired)
            Button { onToggle(watched) } label: {
                Image(systemName: watched ? "checkmark.circle.fill" : "checkmark.circle")
                    .font(.system(size: Theme.s(22)))
                    .foregroundStyle(watched ? Theme.accent : Theme.textSecondary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(watched ? L.markUnwatched : L.markWatched)
        }
        .padding(8)
        .background(isNext ? Theme.accent.opacity(0.12) : (watched ? Color.clear : Theme.glass.opacity(0.5)), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            if isNext { RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.accent.opacity(0.45), lineWidth: 1) }
        }
    }

    private var rowContent: some View {
                HStack(alignment: .top, spacing: 12) {
                    ZStack(alignment: .bottomLeading) {
                        RemoteImage(url: TMDBImage.still(episode.stillPath)) { image in
                            image.resizable().aspectRatio(contentMode: .fill)
                        } placeholder: {
                            Theme.glassHigh
                        }
                        .frame(width: stillWidth, height: stillWidth * 9 / 16)
                        .clipped()
                        Text(episodeCode(episode.seasonNumber, episode.episodeNumber))
                            .font(Theme.mono(10).weight(.semibold))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Color.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 4))
                            .foregroundStyle(Theme.text)
                            .padding(5)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .opacity(watched ? 0.5 : 1)
                    VStack(alignment: .leading, spacing: 3) {
                        if isNext {
                            Text(L.episodeNextBadge).font(Theme.mono(10).weight(.semibold)).foregroundStyle(Theme.accent)
                        }
                        Text(episode.name ?? "").font(Theme.body(15).weight(.medium)).foregroundStyle(Theme.text).lineLimit(2)
                        HStack(spacing: 6) {
                            if let runtime = episode.runtime, runtime > 0 {
                                Text(durationText(minutes: runtime))
                            }
                            if let date = episode.airDate, !date.isEmpty, !episode.hasAired {
                                Text(date)
                            }
                            if downloaded {
                                Image(systemName: "arrow.down.circle.fill").foregroundStyle(Theme.accent)
                                    .accessibilityLabel(L.downloadDone)
                            }
                        }
                        .font(Theme.mono(11))
                        .foregroundStyle(Theme.textSecondary)
                        if let overview = episode.overview, !overview.isEmpty {
                            Text(overview).font(Theme.body(12)).foregroundStyle(Theme.textSecondary).lineLimit(2)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
    }
}

struct WatchDateTarget: Identifiable {
    let title: String
    /// Boşsa film.
    let episodes: [EpisodeRef]
    var id: String { title + episodes.map { "\($0.season)x\($0.episode)" }.joined() }
}

/// İzleme tarihi seçimi (bugün ya da geçmiş bir gün).
struct WatchDateSheet: View {
    let title: String
    let onSave: (Date) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var date = Date()

    var body: some View {
        NavigationStack {
            Form {
                DatePicker(L.watchDate, selection: $date, in: ...Date(), displayedComponents: [.date, .hourAndMinute])
                    .datePickerStyle(.graphical)
                    .tint(Theme.accent)
            }
            .scrollContentBackground(.hidden)
            .background(AmbientBackground())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L.cancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L.save) {
                        onSave(date)
                        dismiss()
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}

/// Dizi durumu rozetleri: iptal edildi, final yaptı, yeni sezon (45 gün içinde başladı ya da yakında başlıyor).
enum SeriesBadges {
    static func of(_ d: TMDBDetail, now: Date = Date()) -> [String] {
        var badges: [String] = []
        switch d.status {
        case "Canceled": badges.append(L.badgeCanceled)
        case "Ended": badges.append(L.badgeEnded)
        default: break
        }
        if let next = d.nextEpisodeToAir, next.episodeNumber == 1, let date = dateOf(next.airDate) {
            badges.append(L.badgeSeasonSoon(next.seasonNumber, shortDate(date)))
        } else if let last = d.lastEpisodeToAir, let premiere = d.seasons?.first(where: { $0.seasonNumber == last.seasonNumber }),
                  last.seasonNumber > 1, let start = dateOf(premiere.airDate),
                  now.timeIntervalSince(start) < 45 * 86400, now >= start {
            badges.append(L.badgeNewSeason(last.seasonNumber))
        }
        if let next = d.nextEpisodeToAir, next.episodeNumber > 1, let date = dateOf(next.airDate) {
            badges.append(L.badgeNextEpisode(shortDate(date)))
        }
        return badges
    }

    static func shortDate(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "tr_TR")
        f.dateFormat = "d MMMM"
        return f.string(from: date)
    }
}

/// Yapım sayfasındaki yazılı simge düğmesi (alt satır).
struct ActionIcon: View {
    let icon: String
    let title: String
    var active = false

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: icon).font(.system(size: Theme.s(21)))
            Text(title)
                .font(Theme.body(11))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .foregroundStyle(active ? Theme.accent : Theme.text)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }
}

/// Geniş yapım sayfasının alt sekmeleri (tasarım C).
enum DetailLowerTab: String, CaseIterable, Identifiable {
    case episodes, cast, series, similar, extras
    var id: String { rawValue }
    var label: String {
        switch self {
        case .cast: return L.cast
        case .similar: return L.detailTabSimilar
        case .series: return L.detailTabSeries
        case .episodes: return L.detailTabEpisodes
        case .extras: return L.detailTabExtras
        }
    }
}
