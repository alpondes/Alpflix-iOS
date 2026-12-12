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
            if model.loading {
                HStack(spacing: 12) {
                    ProgressView().tint(Theme.accent)
                    Text(L.sourcesLoading).font(Theme.body(14)).foregroundStyle(Theme.textSecondary)
                }
                .listRowBackground(Theme.background)
            } else if store.addons.isEmpty {
                Text(L.sourcesNoAddons).font(Theme.body(15)).foregroundStyle(Theme.textSecondary).listRowBackground(Theme.background)
            } else if let error = model.error {
                Text(error).font(Theme.body(15)).foregroundStyle(Theme.textSecondary).listRowBackground(Theme.background)
            } else if model.items.isEmpty {
                Text(L.sourcesEmpty).font(Theme.body(15)).foregroundStyle(Theme.textSecondary).listRowBackground(Theme.background)
            }
            ForEach(model.warnings, id: \.self) { warning in
                Label(warning, systemImage: "exclamationmark.triangle")
                    .font(Theme.body(13))
                    .foregroundStyle(Theme.textSecondary)
                    .listRowBackground(Theme.background)
            }
            if let local = downloads.playRequest(ref: route.ref, season: route.season, episode: route.episode, startMs: route.startMs) {
                Button { playing = local } label: {
                    Label(L.downloadPlayLocal, systemImage: "arrow.down.circle.fill")
                        .font(Theme.body(15).weight(.semibold))
                        .foregroundStyle(Theme.accent)
                }
                .listRowBackground(Theme.background)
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
                        .listRowBackground(Theme.background)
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
                    .listRowBackground(Theme.background)
            }
        }
        .alert(notice ?? "", isPresented: Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })) {
            Button(L.ok, role: .cancel) {}
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Theme.background.ignoresSafeArea())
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
        .disabled(candidate.playableURL == nil)
        .listRowBackground(Theme.background)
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

struct SourceRow: View {
    let candidate: StreamCandidate

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(candidate.info.resolutionLabel)
                    .font(Theme.mono(12).weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Theme.accent.opacity(candidate.info.resolution >= 1080 ? 1 : 0.5), in: RoundedRectangle(cornerRadius: 6))
                    .foregroundStyle(Theme.onAccent)
                if candidate.info.cached {
                    Text(L.cached).font(Theme.mono(11)).foregroundStyle(Theme.accent)
                }
                ForEach(candidate.info.tags, id: \.self) { tag in
                    Text(tag).font(Theme.mono(11)).foregroundStyle(Theme.textSecondary)
                }
                Spacer()
                if let size = candidate.info.sizeGB {
                    Text(String(format: "%.1f GB", size)).font(Theme.mono(12)).foregroundStyle(Theme.textSecondary)
                }
            }
            Text(candidate.info.torrentOnly ? L.sourceTorrentOnly : (candidate.stream.title ?? candidate.stream.description ?? candidate.stream.name ?? ""))
                .font(Theme.body(13))
                .foregroundStyle(candidate.playableURL == nil ? Theme.textSecondary : Theme.text)
                .lineLimit(3)
            Text(candidate.addonName).font(Theme.body(11)).foregroundStyle(Theme.textSecondary)
        }
        .padding(.vertical, 6)
    }
}
