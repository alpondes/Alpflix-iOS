import SwiftUI
import WebKit

/// TMDB'nin bir yapım için verdiği video (YouTube anahtarı).
struct ShortVideo: Hashable {
    let key: String
    let site: String
    let type: String
    let name: String?
    let language: String?
}

/// Akıştaki seçim: hangi video, kaçıncı saniyeden başlayıp nerede bitecek.
struct ShortPick: Hashable {
    let key: String
    let type: String
    let start: Int
    let end: Int?
}

/// Kısa video akışı kuralları (Aşama 7.15; Android `Shorts` ile aynı): YouTube API yok, anahtarlar TMDB'den, oynatma resmî
/// YouTube gömme oynatıcısında. Klip, teaser, featurette öne; yalnız fragman varsa açılışı atlayan ~50 sn'lik parça.
enum Shorts {
    private static let typeOrder = ["Clip", "Teaser", "Featurette", "Behind the Scenes", "Bloopers", "Opening Credits", "Trailer"]
    static let trailerStart = 8
    static let trailerLength = 50

    static func pick(_ videos: [ShortVideo], seed: Int = 0) -> ShortPick? {
        let youtube = videos.filter { $0.site.lowercased() == "youtube" && !$0.key.trimmingCharacters(in: .whitespaces).isEmpty && typeOrder.contains($0.type) }
        guard !youtube.isEmpty else { return nil }
        func lang(_ v: ShortVideo) -> Int { v.language == "tr" ? 0 : (v.language == "en" ? 1 : 2) }
        let bestType = youtube.map { typeOrder.firstIndex(of: $0.type)! }.min()!
        let sameType = youtube.filter { typeOrder.firstIndex(of: $0.type) == bestType }
        let bestLang = sameType.map(lang).min()!
        let options = sameType.filter { lang($0) == bestLang }
        let v = options[((seed % options.count) + options.count) % options.count]
        return v.type == "Trailer" ? ShortPick(key: v.key, type: v.type, start: trailerStart, end: trailerStart + trailerLength)
            : ShortPick(key: v.key, type: v.type, start: 0, end: nil)
    }

    /// Kaynakları sırayla harmanlar; aynı yapım bir kez, `exclude`'dakiler hiç.
    static func interleave<T>(_ sources: [[T]], key: (T) -> String, exclude: Set<String>) -> [T] {
        var out: [T] = []
        var seen = exclude
        let maxCount = sources.map(\.count).max() ?? 0
        for i in 0..<maxCount {
            for list in sources where i < list.count {
                if seen.insert(key(list[i])).inserted { out.append(list[i]) }
            }
        }
        return out
    }

    static func typeLabel(_ type: String) -> String {
        switch type {
        case "Clip": return L.shortsTypeClip
        case "Teaser": return L.shortsTypeTeaser
        case "Behind the Scenes", "Featurette": return L.shortsTypeBehind
        case "Bloopers": return L.shortsTypeBloopers
        case "Opening Credits": return L.shortsTypeOpening
        default: return L.shortsTypeTrailer
        }
    }
}

/// Resmî YouTube gömme oynatıcısı (IFrame API, WKWebView). Akış adresi ayıklanmaz; gömmesi kapalı videoda `onError`.
struct YouTubeEmbed: UIViewRepresentable {
    let pick: ShortPick
    let muted: Bool
    let playing: Bool
    /// Oynatıcı denetimleri ve sonunda başa sarma (kısa videolarda denetim yok, döngü var; Ekstralar'da tersi; 8.7).
    var controls = false
    var loop = true
    var onError: () -> Void = {}

    func makeCoordinator() -> Coordinator { Coordinator(onError: onError) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.userContentController.add(context.coordinator, name: "yt")
        let web = WKWebView(frame: .zero, configuration: config)
        web.isOpaque = false
        web.backgroundColor = .clear
        web.scrollView.isScrollEnabled = false
        web.loadHTMLString(html, baseURL: URL(string: "https://www.youtube-nocookie.com"))
        context.coordinator.web = web
        return web
    }

    func updateUIView(_ web: WKWebView, context: Context) {
        context.coordinator.onError = onError
        web.evaluateJavaScript(playing ? "window.alpPlay && alpPlay()" : "window.alpPause && alpPause()")
        web.evaluateJavaScript(muted ? "window.alpMute && alpMute(true)" : "window.alpMute && alpMute(false)")
    }

    static func dismantleUIView(_ web: WKWebView, coordinator: Coordinator) {
        web.evaluateJavaScript("window.alpPause && alpPause()")
        web.configuration.userContentController.removeScriptMessageHandler(forName: "yt")
    }

    private var html: String {
        let end = pick.end.map { ", end: \($0)" } ?? ""
        return """
        <!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1,user-scalable=no">
        <style>html,body{margin:0;background:transparent;height:100%;overflow:hidden}#p{position:absolute;inset:0;width:100%;height:100%}</style>
        </head><body><div id="p"></div>
        <script src="https://www.youtube.com/iframe_api"></script>
        <script>
        var player;
        function onYouTubeIframeAPIReady(){
          player = new YT.Player('p', {videoId: '\(pick.key)', host: 'https://www.youtube-nocookie.com',
            playerVars: {playsinline: 1, autoplay: \(playing ? 1 : 0), mute: \(muted ? 1 : 0), controls: \(controls ? 1 : 0), rel: 0, modestbranding: 1, start: \(pick.start)\(end)},
            events: {
              onError: function(){ window.webkit.messageHandlers.yt.postMessage('error'); },
              onStateChange: function(e){ if (\(loop ? "true" : "false") && e.data === 0) { player.seekTo(\(pick.start)); player.playVideo(); } }
            }});
        }
        function alpPlay(){ if (player && player.playVideo) player.playVideo(); }
        function alpPause(){ if (player && player.pauseVideo) player.pauseVideo(); }
        function alpMute(m){ if (!player || !player.mute) return; if (m) player.mute(); else player.unMute(); }
        </script></body></html>
        """
    }

    final class Coordinator: NSObject, WKScriptMessageHandler {
        var onError: () -> Void
        weak var web: WKWebView?
        init(onError: @escaping () -> Void) { self.onError = onError }

        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            if message.body as? String == "error" { DispatchQueue.main.async { self.onError() } }
        }
    }
}

struct ShortItem: Identifiable, Hashable {
    let ref: MediaRef
    let imdbId: String?
    let overview: String?
    let pick: ShortPick
    var id: String { ref.id }
}

/// Akış verisi (Android `ShortsViewModel`): izlenmemiş trend ve popüler yapımlarla Türk yapımları; izlenen, bitirilen,
/// bırakılan ve "İlgilenmiyorum" denenler girmez. Videosu olmayan ya da gömmesi kapalı olan düşer.
@MainActor
@Observable
final class ShortsModel {
    var items: [ShortItem] = []
    var loading = false
    var failed = false
    var exhausted = false
    @ObservationIgnored private var queue: [MediaRef] = []
    @ObservationIgnored private var shown = Set<String>()
    @ObservationIgnored private var page = 0
    private static let batch = 6
    private static let maxPages = 15

    func loadMore(_ store: LibraryStore) async {
        guard !loading, !exhausted else { return }
        loading = true
        defer { loading = false }
        let excluded = Set(store.events.map { "\($0.type.rawValue):\($0.tmdbId)" })
            .union(store.titles.values.filter { $0.status == .COMPLETED || $0.status == .DROPPED }.map(\.ref.id))
            .union(store.hidden.keys)
        var added: [ShortItem] = []
        var rounds = 0
        while added.count < Self.batch && rounds < 4 {
            rounds += 1
            if queue.count < Self.batch { await refill(excluded: excluded) }
            if queue.isEmpty { break }
            let take = Array(queue.prefix(Self.batch * 2))
            queue.removeFirst(take.count)
            added += await resolve(take)
        }
        failed = added.isEmpty && items.isEmpty
        exhausted = added.isEmpty && queue.isEmpty && page >= Self.maxPages
        items += added
    }

    private func refill(excluded: Set<String>) async {
        guard page < Self.maxPages else { return }
        page += 1
        let p = page
        let client = TMDBClient.shared
        async let trending = (try? await client.trending(page: p)) ?? []
        async let tv = (try? await client.names(client.list(.tv, "popular", page: p).results, fallback: .tv)) ?? []
        async let now = (try? await client.names(client.list(.movie, "now_playing", page: p).results, fallback: .movie)) ?? []
        async let movies = (try? await client.names(client.list(.movie, "popular", page: p).results, fallback: .movie)) ?? []
        let turkishTv = p == 1 ? ((try? await client.turkish(.tv)) ?? []) : []
        let turkishMovies = p == 1 ? ((try? await client.turkish(.movie)) ?? []) : []
        let sources = await [trending, tv, now, turkishTv, movies, turkishMovies]
        let queued = Set(queue.map(\.id))
        queue += Shorts.interleave(sources, key: \.id, exclude: excluded.union(shown).union(queued))
    }

    private func resolve(_ refs: [MediaRef]) async -> [ShortItem] {
        let found: [ShortItem?] = await refs.concurrentMap(limit: 4) { ref in
            guard let d = try? await TMDBClient.shared.detail(ref.type, ref.tmdbId) else { return nil }
            let videos = (d.videos?.results ?? []).map {
                ShortVideo(key: $0.key, site: $0.site ?? "", type: $0.type ?? "", name: $0.name, language: $0.iso6391)
            }
            guard let pick = Shorts.pick(videos, seed: ref.tmdbId) else { return nil }
            return ShortItem(ref: ref, imdbId: d.imdb, overview: d.overview, pick: pick)
        }
        return found.compactMap { $0 }.filter { shown.insert($0.id).inserted }
    }

    func remove(_ item: ShortItem) { items.removeAll { $0.id == item.id } }
}

/// Kısa videolar: dikey sayfalı akış, yalnız görünen video oynar (resmî YouTube gömme).
struct ShortsView: View {
    @Environment(LibraryStore.self) private var store
    @State private var model = ShortsModel()
    @State private var current: String?
    @State private var muted = true
    @State private var message: String?

    var body: some View {
        ZStack {
            Color(red: 0.03, green: 0.03, blue: 0.04).ignoresSafeArea()
            if model.items.isEmpty {
                if model.loading {
                    ProgressView().tint(Theme.accent)
                } else {
                    MessageView(text: model.failed ? L.shortsFailed : L.shortsEmpty) { Task { await model.loadMore(store) } }
                }
            } else {
                ScrollView(.vertical) {
                    LazyVStack(spacing: 0) {
                        ForEach(model.items) { item in
                            page(item)
                                .containerRelativeFrame([.horizontal, .vertical])
                                .id(item.id)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.paging)
                .scrollPosition(id: $current)
                .scrollIndicators(.hidden)
                .ignoresSafeArea(edges: .bottom)
            }
            if let message {
                Text(message).font(Theme.body(14)).padding(.horizontal, 14).padding(.vertical, 9)
                    .background(Theme.surfaceHigh, in: Capsule()).foregroundStyle(Theme.text)
                    .frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 40)
                    .task { try? await Task.sleep(for: .seconds(2)); self.message = nil }
            }
        }
        .navigationTitle(L.shortsTitle)
        .navigationBarTitleDisplayMode(.inline)
        .task { if model.items.isEmpty { await model.loadMore(store) } }
        .onChange(of: current) { _, id in
            guard let id, let index = model.items.firstIndex(where: { $0.id == id }) else { return }
            if model.items.count - index <= 3 { Task { await model.loadMore(store) } }
        }
    }

    private func page(_ item: ShortItem) -> some View {
        let active = (current ?? model.items.first?.id) == item.id
        return ZStack(alignment: .bottomLeading) {
            BackdropImage(url: TMDBImage.backdrop(item.ref.backdropPath), height: 300)
                .opacity(0.25)
                .frame(maxHeight: .infinity)
            if active {
                YouTubeEmbed(pick: item.pick, muted: muted, playing: true) { model.remove(item) }
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            LinearGradient(colors: [.clear, .black.opacity(0.85)], startPoint: .center, endPoint: .bottom).allowsHitTesting(false)
            HStack(alignment: .bottom, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(Shorts.typeLabel(item.pick.type).uppercaseTr).font(Theme.body(11).weight(.semibold)).tracking(1).foregroundStyle(Theme.accent)
                    Text(item.ref.title).font(Theme.title(24)).foregroundStyle(Theme.text).lineLimit(2)
                    if let y = item.ref.year { Text(String(y)).font(Theme.mono(12)).foregroundStyle(Theme.textSecondary) }
                    if let o = item.overview, !o.isEmpty { Text(o).font(Theme.body(13)).foregroundStyle(Theme.text.opacity(0.85)).lineLimit(3) }
                }
                Spacer(minLength: 0)
                VStack(spacing: 18) {
                    action(muted ? "speaker.slash.fill" : "speaker.wave.2.fill", muted ? L.shortsUnmute : L.shortsMute) { muted.toggle() }
                    action("bookmark", L.shortsWatchlist) {
                        store.setStatus(item.ref, .PLAN_TO_WATCH, imdbId: item.imdbId)
                        message = L.shortsAdded
                    }
                    action("eye.slash", L.shortsNotInterested) {
                        store.setHidden(item.ref, true)
                        model.remove(item)
                        message = L.shortsHidden
                    }
                    NavigationLink(value: item.ref) { actionLabel("info.circle", L.shortsDetail) }.buttonStyle(.plain)
                }
            }
            .padding(Theme.gutter)
            .padding(.bottom, 24)
        }
        .clipped()
    }

    private func action(_ icon: String, _ label: String, _ run: @escaping () -> Void) -> some View {
        Button(action: run) { actionLabel(icon, label) }.buttonStyle(.plain)
    }

    private func actionLabel(_ icon: String, _ label: String) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon).font(.system(size: Theme.s(20))).frame(width: 46, height: 46).glassCapsule()
            Text(label).font(Theme.body(10)).lineLimit(1)
        }
        .foregroundStyle(Theme.text)
        .frame(width: 70)
    }
}
