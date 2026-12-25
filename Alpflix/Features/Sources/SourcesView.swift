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
    @Environment(LibraryStore.self) private var store
    @State private var model = SourcesModel()
    private var downloads = DownloadStore.shared
    @State private var playing: PlayRequest?
    @State private var notice: String?
    @State private var autoTried = false
    /// Açılan sürüm grupları (8.9).
    @State private var expanded: Set<String> = []

    var body: some View {
        List {
            // Stremio gibi (3.30): üstte yapımın adı ve bölümü, arkada görseli.
            header
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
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
            // Sürümlere göre gruplar (8.9); tek sürüm varsa düz liste.
            let groups = SourceGroups.make(model.items)
            ForEach(groups) { group in
                let open = groups.count == 1 || expanded.contains(group.key)
                Section {
                    ForEach(open ? group.items : Array(group.items.prefix(sourceGroupPreview))) { candidate in
                        sourceRow(candidate)
                    }
                    if !open && group.items.count > sourceGroupPreview {
                        Button { expanded.insert(group.key) } label: {
                            Label(L.sourcesMore(group.items.count - sourceGroupPreview), systemImage: "chevron.down")
                                .font(Theme.body(13).weight(.semibold))
                                .foregroundStyle(Theme.accent)
                        }
                        .listRowBackground(Color.clear)
                    }
                } header: {
                    if groups.count > 1 {
                        HStack {
                            Text(group.title).font(Theme.mono(12).weight(.semibold)).foregroundStyle(Theme.text)
                            Spacer()
                            Text(L.sourcesCount(group.items.count)).font(Theme.mono(11)).foregroundStyle(Theme.textSecondary)
                        }
                    }
                }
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
        .scrollContentBackground(.hidden)
        .background(BackdropBackground(path: route.ref.backdropPath))
        .navigationTitle(title)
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
        .listRowSeparator(.hidden)
        .listRowInsets(EdgeInsets(top: 5, leading: Theme.gutter, bottom: 5, trailing: Theme.gutter))
        .swipeActions(edge: .trailing) {
            if downloadable(candidate) {
                Button { download(candidate) } label: { Label(L.download, systemImage: "arrow.down.circle") }
                    .tint(Theme.accent)
            }
        }
        .contextMenu {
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

/// Kaynak satırı (Stremio gibi): solda eklenti ve çözünürlük, ortada kaynağın adı ve özellikleri, sağda oynat.
struct SourceRow: View {
    let candidate: StreamCandidate

    private var playable: Bool { candidate.playableURL != nil }

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text(candidate.addonName)
                    .font(Theme.body(13).weight(.semibold))
                    .foregroundStyle(Theme.text)
                    .lineLimit(2)
                Text(candidate.info.resolutionLabel)
                    .font(Theme.mono(12).weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Theme.accent.opacity(candidate.info.resolution >= 1080 ? 1 : 0.5), in: RoundedRectangle(cornerRadius: 6))
                    .foregroundStyle(Theme.onAccent)
            }
            .frame(width: Theme.s(96), alignment: .leading)
            VStack(alignment: .leading, spacing: 6) {
                Text(candidate.info.torrentOnly ? L.sourceTorrentOnly : (candidate.stream.title ?? candidate.stream.description ?? candidate.stream.name ?? ""))
                    .font(Theme.body(13))
                    .foregroundStyle(playable ? Theme.text : Theme.textSecondary)
                    .lineLimit(3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 8) {
                    if candidate.info.cached {
                        Label(L.cached, systemImage: "bolt.fill").font(Theme.mono(11)).foregroundStyle(Theme.accent)
                    }
                    ForEach(candidate.info.tags, id: \.self) { tag in
                        Text(tag).font(Theme.mono(11)).foregroundStyle(Theme.textSecondary)
                    }
                    if let size = candidate.info.sizeGB {
                        Text(String(format: "%.1f GB", size)).font(Theme.mono(11)).foregroundStyle(Theme.textSecondary)
                    }
                }
                .lineLimit(1)
            }
            Image(systemName: "play.fill")
                .font(.system(size: Theme.s(13), weight: .semibold))
                .foregroundStyle(playable ? Theme.onAccent : Theme.textSecondary)
                .frame(width: Theme.s(36), height: Theme.s(36))
                .background(playable ? Theme.accent : Theme.glassHigh, in: Circle())
        }
        .padding(14)
        .glassCard(radius: 18)
        .contentShape(RoundedRectangle(cornerRadius: 18))
    }
}
