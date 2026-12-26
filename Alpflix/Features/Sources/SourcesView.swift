import SwiftUI

/// Oynatıcıya giden istek.
struct PlayRequest: Identifiable, Hashable {
    let ref: MediaRef
    let imdbId: String
    let season: Int?
    let episode: Int?
    let episodeTitle: String?
    let url: URL
    let bingeGroup: String?
    let startMs: Int64
    /// Kaynağın dosya adı (eklenti altyazısını eşleştirmek için).
    var filename: String? = nil
    /// İndirilen yapımda cihazdaki altyazılar.
    var localSubtitles: [AddonSubtitle] = []

    var id: String { "\(ref.id):\(season ?? 0):\(episode ?? 0):\(url.absoluteString.hashValue)" }
    var isEpisode: Bool { season != nil && episode != nil }
}

@MainActor
@Observable
final class SourcesModel {
    var items: [StreamCandidate] = []
    var loading = true
    var imdbId: String?
    var error: String?
    /// Yanıt vermeyen ya da yavaş eklentiler (8.10; yalnız ad).
    var warnings: [String] = []

    func load(_ route: SourcesRoute, addons: [InstalledAddon]) async {
        loading = true
        defer { loading = false }
        var imdb = route.imdbId
        if imdb == nil {
            imdb = try? await TMDBClient.shared.detail(route.ref.type, route.ref.tmdbId).imdb
        }
        imdbId = imdb
        guard let imdb, !imdb.isEmpty else {
            error = L.noImdb
            return
        }
        let id = AddonClient.stremioId(imdb: imdb, season: route.season, episode: route.episode)
        let result = await AddonClient.allStreamsReport(addons, type: route.ref.type.addonType, id: id)
        items = result.items
        warnings = result.reports.compactMap(\.warning)
    }
}

/// Eklentilerden gelen kaynaklar; hazır (debrid önbelleğinde) ve yüksek çözünürlüklüler önce.
struct SourcesView: View {
    let route: SourcesRoute
    /// Yapım sayfasının sağ panelinde (Mac/iPad, tasarım C): başlık, zemin ve gezinme başlığı yok.
    var embedded = false
    @Environment(LibraryStore.self) private var store
    @State private var model = SourcesModel()
    var downloads = DownloadStore.shared
    @State private var playing: PlayRequest?
    @State private var notice: String?
    @State private var autoTried = false
    /// Çözünürlük süzgeci (3.32): nil hepsi.
    @State private var resolution: Int?

    var body: some View {
        List {
            // Üstte yapımın adı ve bölümü (panelde yok: yapım sayfası zaten gösteriyor).
            if !embedded {
                header
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }
            if model.loading {
                HStack(spacing: 12) {
                    ProgressView().tint(Theme.accent)
                    Text(L.sourcesLoading).font(Theme.body(14)).foregroundStyle(Theme.textSecondary)
                }
                .listRowBackground(Color.clear)
            } else if store.addons.isEmpty {
                Text(L.sourcesNoAddons).font(Theme.body(15)).foregroundStyle(Theme.textSecondary).listRowBackground(Color.clear)
            } else if let error = model.error {
                Text(error).font(Theme.body(15)).foregroundStyle(Theme.textSecondary).listRowBackground(Color.clear)
            } else if model.items.isEmpty {
                Text(L.sourcesEmpty).font(Theme.body(15)).foregroundStyle(Theme.textSecondary).listRowBackground(Color.clear)
            }
            ForEach(model.warnings, id: \.self) { warning in
                Label(warning, systemImage: "exclamationmark.triangle")
                    .font(Theme.body(13))
                    .foregroundStyle(Theme.textSecondary)
                    .listRowBackground(Color.clear)
            }
            if let local = downloads.playRequest(ref: route.ref, season: route.season, episode: route.episode, startMs: route.startMs) {
                Button { playing = local } label: {
                    Label(L.downloadPlayLocal, systemImage: "arrow.down.circle.fill")
                        .font(Theme.body(15).weight(.semibold))
                        .foregroundStyle(Theme.accent)
                }
                .listRowBackground(Color.clear)
            }
            // Tasarım C (3.32): en iyi eşleşme tek kart, çözünürlük süzgeci, tek satırlık kaynaklar.
            if let best = bestMatch {
                bestCard(best)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 6, leading: Theme.gutter, bottom: 6, trailing: Theme.gutter))
            }
            if model.items.count > 1 {
                resolutionChips
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 6, leading: Theme.gutter, bottom: 2, trailing: Theme.gutter))
            }
            ForEach(ResolutionBuckets.filter(model.items, resolution)) { candidate in
                sourceRow(candidate)
            }
            if !model.items.isEmpty {
                Text(L.downloadSwipeHint)
                    .font(Theme.body(12))
                    .foregroundStyle(Theme.textSecondary)
                    .listRowBackground(Color.clear)
            }
        }
        .alert(notice ?? "", isPresented: Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })) {
            Button(L.ok, role: .cancel) {}
        }
        .listStyle(.plain)
        .accessibilityIdentifier("sources")
        .scrollContentBackground(.hidden)
        .background { if !embedded { BackdropBackground(path: route.ref.backdropPath) } }
        .navigationTitle(embedded ? "" : title)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await model.load(route, addons: store.addons)
            autoPlay()
        }
        .fullScreenCover(item: $playing) { request in
            PlaybackScreen(request: request)
                .environment(store)
        }
    }

    private func sourceRow(_ candidate: StreamCandidate) -> some View {
        Button {
            play(candidate)
        } label: {
            SourceRow(candidate: candidate)
        }
        .buttonStyle(.plain)
        .disabled(candidate.playableURL == nil)
        .listRowBackground(Color.clear)
        .listRowSeparatorTint(Color.white.opacity(0.08))
        .listRowInsets(EdgeInsets(top: 0, leading: Theme.gutter, bottom: 0, trailing: Theme.gutter))
        .swipeActions(edge: .trailing) {
            if downloadable(candidate) {
                Button { download(candidate) } label: { Label(L.download, systemImage: "arrow.down.circle") }
                    .tint(Theme.accent)
            }
        }
        .contextMenu {
            // Uzun sürüm adı ve eklentinin kendi açıklaması yalnız burada (satır sade kalır).
            Text(candidate.stream.title ?? candidate.stream.description ?? candidate.stream.name ?? "")
            if downloadable(candidate) {
                Button { download(candidate) } label: { Label(L.download, systemImage: "arrow.down.circle") }
                if let url = candidate.playableURL {
                    ExternalPlayerMenu(stream: url, opened: {}, failed: { notice = $0 }) {
                        Label(L.openExternal, systemImage: "arrow.up.forward.app")
                    }
                }
            }
        }
    }

    /// Kurallara en uyan kaynak; kural yoksa ya da uymuyorsa ilk hazır kaynak.
    private var bestMatch: StreamCandidate? {
        guard model.items.count > 1 else { return nil }
        return SourceRules.select(model.items, rules: SourceRules.stored)
            ?? model.items.first { $0.info.cached && $0.playableURL != nil }
    }

    private func bestCard(_ candidate: StreamCandidate) -> some View {
        Button { play(candidate) } label: {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(L.sourcesBestMatch).font(Theme.body(11).weight(.semibold)).foregroundStyle(Theme.accent)
                    Text(SourceRow.headline(candidate)).font(Theme.title(18)).foregroundStyle(Theme.text).lineLimit(1)
                    Text(SourceRow.detail(candidate)).font(Theme.mono(12)).foregroundStyle(Theme.textSecondary).lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: "play.fill")
                    .font(.system(size: Theme.s(17), weight: .semibold))
                    .foregroundStyle(Theme.onAccent)
                    .frame(width: Theme.s(50), height: Theme.s(50))
                    .background(Theme.accent, in: Circle())
            }
            .padding(16)
            .background(Theme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Theme.accent.opacity(0.45), lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 20))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L.sourcesBestMatch + ", " + SourceRow.headline(candidate))
    }

    /// Çözünürlük süzgeci: Hepsi, 4K, 1080p, 720p, Diğer (sayılarıyla).
    private var resolutionChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(ResolutionBuckets.make(model.items)) { bucket in
                    let selected = bucket.resolution == resolution
                    Button { resolution = bucket.resolution } label: {
                        Text(L.sourcesBucket(bucket.resolution, bucket.count))
                            .font(Theme.body(13).weight(selected ? .semibold : .regular))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(selected ? Theme.text : Theme.glass, in: Capsule())
                            .foregroundStyle(selected ? Theme.background : Theme.text)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    /// Yapımın adı, bölüm kodu ve adı.
    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(route.ref.title).font(Theme.title(26)).tracking(-0.4).foregroundStyle(Theme.text).lineLimit(2)
            if let s = route.season, let e = route.episode {
                HStack(spacing: 8) {
                    Text(episodeCode(s, e)).font(Theme.mono(13).weight(.semibold)).foregroundStyle(Theme.accent)
                    if let name = route.episodeTitle, !name.isEmpty {
                        Text(name).font(Theme.body(15)).foregroundStyle(Theme.text.opacity(0.85)).lineLimit(1)
                    }
                }
            } else if let year = route.ref.year {
                Text(String(year)).font(Theme.mono(13)).foregroundStyle(Theme.textSecondary)
            }
        }
        .padding(.top, 8)
        .padding(.bottom, 4)
    }

    private var title: String {
        if let s = route.season, let e = route.episode { return "\(route.ref.title) · \(episodeCode(s, e))" }
        return route.ref.title
    }

    private func downloadable(_ candidate: StreamCandidate) -> Bool {
        candidate.playableURL?.scheme?.hasPrefix("http") == true && !candidate.info.torrentOnly
    }

    private func download(_ candidate: StreamCandidate) {
        guard let imdb = model.imdbId else { return }
        notice = downloads.enqueue(
            ref: route.ref,
            imdbId: imdb,
            season: route.season,
            episode: route.episode,
            episodeTitle: route.episodeTitle,
            candidate: candidate,
            addons: store.addons
        ) ?? L.downloadStarted
    }

    /// Oynat/Devam ile açıldıysa kurallara uyan ilk kaynak kendiliğinden oynar; uyan yoksa liste kalır.
    /// Oynatıcı kapanınca liste görünür, istenen kaynak elle seçilir.
    private func autoPlay() {
        guard route.auto, !autoTried, SourceRules.autoPick, playing == nil else { return }
        autoTried = true
        if let pick = SourceRules.select(model.items, rules: SourceRules.stored) {
            play(pick)
        } else if !model.items.isEmpty {
            notice = L.sourceRulesNoMatch
        }
    }

    private func play(_ candidate: StreamCandidate) {
        guard let url = candidate.playableURL, let imdb = model.imdbId else { return }
        // Ayarlarda harici oynatıcı seçiliyse http kaynaklar orada açılır (Android "Harici oynatıcı kullan").
        if let app = ExternalPlayer.preferred, downloadable(candidate) {
            ExternalPlayer.open(app, stream: url) { ok in
                if !ok { notice = L.externalPlayerMissing(app.name) }
            }
            return
        }
        playing = PlayRequest(
            ref: route.ref,
            imdbId: imdb,
            season: route.season,
            episode: route.episode,
            episodeTitle: route.episodeTitle,
            url: url,
            bingeGroup: candidate.stream.behaviorHints?.bingeGroup,
            startMs: route.startMs,
            filename: candidate.stream.behaviorHints?.filename
        )
    }
}

/// Kaynak satırı (tasarım C, 3.32): solda çözünürlük, ortada "Hazır · etiketler" ve "boyut · eklenti", sağda oynat.
/// Uzun sürüm adı basılı tutunca açılan menüde.
struct SourceRow: View {
    let candidate: StreamCandidate

    private var playable: Bool { candidate.playableURL != nil }

    /// "Hazır · DV · HDR" ya da "Önbellekte değil"; yalnız torrentte o not.
    static func headline(_ c: StreamCandidate) -> String {
        if c.info.torrentOnly { return L.sourceTorrentOnly }
        let state = c.info.cached ? L.cached : L.sourcesNotCached
        return ([c.info.resolutionLabel, state] + c.info.tags).joined(separator: " · ")
    }

    static func detail(_ c: StreamCandidate) -> String {
        [c.info.sizeGB.map { String(format: "%.1f GB", $0) }, c.addonName].compactMap { $0 }.joined(separator: " · ")
    }

    var body: some View {
        HStack(spacing: 12) {
            Text(candidate.info.resolutionLabel)
                .font(Theme.mono(12).weight(.semibold))
                .foregroundStyle(candidate.info.cached && playable ? Theme.accent : Theme.textSecondary)
                .frame(width: Theme.s(52), alignment: .leading)
            VStack(alignment: .leading, spacing: 3) {
                Text(([candidate.info.torrentOnly ? L.sourceTorrentOnly : (candidate.info.cached ? L.cached : L.sourcesNotCached)] + candidate.info.tags).joined(separator: " · "))
                    .font(Theme.body(15))
                    .foregroundStyle(playable ? Theme.text : Theme.textSecondary)
                    .lineLimit(1)
                Text(Self.detail(candidate)).font(Theme.mono(11)).foregroundStyle(Theme.textSecondary).lineLimit(1)
            }
            Spacer(minLength: 8)
            Image(systemName: "play.fill")
                .font(.system(size: Theme.s(14)))
                .foregroundStyle(playable ? Theme.text : Theme.textSecondary.opacity(0.5))
        }
        .padding(.vertical, 13)
        .contentShape(Rectangle())
    }
}
