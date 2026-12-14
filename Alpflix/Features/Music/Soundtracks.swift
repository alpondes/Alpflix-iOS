import AVFoundation
import SwiftUI

struct SoundtrackAlbum: Hashable, Identifiable {
    let id: Int
    let name: String
    let artist: String
    let artwork: URL?
    let year: Int?
    /// Apple Music/iTunes sayfası (aboneliğinle tamamı orada çalar).
    let url: URL?
    let trackCount: Int
}

struct SoundtrackTrack: Hashable, Identifiable {
    let id: Int
    let name: String
    let artist: String
    /// 30 saniyelik önizleme.
    let previewUrl: URL?
    let durationMs: Int?
    let disc: Int
    let number: Int
    let url: URL?
}

/// iTunes Arama API'si (Apple'ın anahtarsız, resmî servisi; Android `Soundtracks` ile aynı kurallar): albüm adı yapımın
/// adını kelime olarak içermeli; soundtrack sözcükleri, yıl yakınlığı ve parça sayısı öne alır.
enum Soundtracks {
    private static let keywords = [
        "soundtrack", "original score", "original motion picture", "music from", "original series", "ost",
        "score", "müzikleri", "film müziği", "dizi müziği", "original television", "music by",
    ]

    private static func results(_ data: Data) -> [[String: Any]] {
        ((try? JSONSerialization.jsonObject(with: data)) as? [String: Any])?["results"] as? [[String: Any]] ?? []
    }

    private static func str(_ o: [String: Any], _ key: String) -> String? {
        if let s = o[key] as? String, !s.isEmpty, s != "null" { return s }
        if let n = o[key] as? NSNumber { return n.stringValue }
        return nil
    }

    private static func int(_ o: [String: Any], _ key: String) -> Int? { str(o, key).flatMap { Int($0) } }

    static func albums(_ data: Data) -> [SoundtrackAlbum] {
        results(data).compactMap { o in
            guard str(o, "wrapperType") == "collection", let id = int(o, "collectionId"), let name = str(o, "collectionName") else { return nil }
            return SoundtrackAlbum(
                id: id, name: name, artist: str(o, "artistName") ?? "",
                artwork: str(o, "artworkUrl100").map { $0.replacingOccurrences(of: "100x100bb", with: "600x600bb") }.flatMap(URL.init(string:)),
                year: str(o, "releaseDate").flatMap { Int($0.prefix(4)) },
                url: str(o, "collectionViewUrl").flatMap(URL.init(string:)),
                trackCount: int(o, "trackCount") ?? 0
            )
        }
    }

    static func tracks(_ data: Data) -> [SoundtrackTrack] {
        results(data).compactMap { o -> SoundtrackTrack? in
            guard str(o, "wrapperType") == "track", let id = int(o, "trackId"), let name = str(o, "trackName") else { return nil }
            return SoundtrackTrack(
                id: id, name: name, artist: str(o, "artistName") ?? "",
                previewUrl: str(o, "previewUrl").flatMap(URL.init(string:)),
                durationMs: int(o, "trackTimeMillis"),
                disc: int(o, "discNumber") ?? 1, number: int(o, "trackNumber") ?? 0,
                url: str(o, "trackViewUrl").flatMap(URL.init(string:))
            )
        }
        .sorted { ($0.disc, $0.number) < ($1.disc, $1.number) }
    }

    /// Yapıma ait albümler, en uygundan başlayarak.
    static func match(_ albums: [SoundtrackAlbum], titles: [String], year: Int?) -> [SoundtrackAlbum] {
        var seenNames = Set<String>()
        let names = titles.map(normalize).filter { $0.count >= 2 && seenNames.insert($0).inserted }
        guard !names.isEmpty else { return [] }
        var seen = Set<Int>()
        let candidates = albums.filter { seen.insert($0.id).inserted }
            .filter { album in let n = normalize(album.name); return names.contains { containsWords(n, $0) } }
        func keyword(_ a: SoundtrackAlbum) -> Bool { let n = normalize(a.name); return keywords.contains { n.contains($0) } }
        func distance(_ a: SoundtrackAlbum) -> Int {
            guard let year, let y = a.year else { return 50 }
            return min(abs(y - year), 50)
        }
        return Recaps.stable(candidates) { a, b in
            if keyword(a) != keyword(b) { return keyword(a) }
            if distance(a) != distance(b) { return distance(a) < distance(b) }
            return a.trackCount > b.trackCount
        }
    }

    /// Arama terimleri: özgün ad + "soundtrack", yerel ad farklıysa yerel ad + "müzikleri".
    static func queries(title: String, originalTitle: String?) -> [String] {
        var out = ["\(originalTitle ?? title) soundtrack"]
        if let originalTitle, normalize(originalTitle) != normalize(title) { out.append("\(title) müzikleri") }
        return out
    }

    /// Kelime sınırıyla geçiyor mu (harf ya da rakam komşusu yok).
    static func containsWords(_ text: String, _ phrase: String) -> Bool {
        var search = text.startIndex..<text.endIndex
        while let range = text.range(of: phrase, range: search) {
            let before = range.lowerBound == text.startIndex ? nil : text[text.index(before: range.lowerBound)]
            let after = range.upperBound == text.endIndex ? nil : text[range.upperBound]
            let isWord: (Character?) -> Bool = { $0.map { $0.isLetter || $0.isNumber } ?? false }
            if !isWord(before) && !isWord(after) { return true }
            search = text.index(after: range.lowerBound)..<text.endIndex
        }
        return false
    }

    /// Küçük harf (Türkçe), kesme işaretleri atılır, harf/rakam dışı boşluk olur.
    static func normalize(_ text: String) -> String {
        let lower = text.lowercased(with: Locale(identifier: "tr_TR")).replacingOccurrences(of: "[’'`]", with: "", options: .regularExpression)
        var out = ""
        var space = false
        for ch in lower {
            if ch.isLetter || ch.isNumber {
                if space && !out.isEmpty { out.append(" ") }
                out.append(ch)
                space = false
            } else {
                space = true
            }
        }
        return out
    }
}

/// Önce Türkiye, bulunamazsa ABD mağazası; sonuçlar oturum boyunca bellekte.
actor SoundtrackClient {
    static let shared = SoundtrackClient()
    private var albumCache: [String: [(album: SoundtrackAlbum, country: String)]] = [:]
    private var trackCache: [Int: [SoundtrackTrack]] = [:]
    private static let countries = ["TR", "US"]
    private static let maxAlbums = 4

    func albums(key: String, title: String, originalTitle: String?, year: Int?) async -> [(album: SoundtrackAlbum, country: String)] {
        if let cached = albumCache[key] { return cached }
        let titles = [title] + (originalTitle.map { [$0] } ?? [])
        var found: [(album: SoundtrackAlbum, country: String)] = []
        for country in Self.countries {
            var all: [SoundtrackAlbum] = []
            for term in Soundtracks.queries(title: title, originalTitle: originalTitle) {
                if let data = await get("https://itunes.apple.com/search", ["term": term, "media": "music", "entity": "album", "limit": "25", "country": country]) {
                    all += Soundtracks.albums(data)
                }
            }
            found = Soundtracks.match(all, titles: titles, year: year).prefix(Self.maxAlbums).map { (album: $0, country: country) }
            if !found.isEmpty { break }
        }
        albumCache[key] = found
        return found
    }

    func tracks(_ album: SoundtrackAlbum, country: String) async -> [SoundtrackTrack] {
        if let cached = trackCache[album.id] { return cached }
        let data = await get("https://itunes.apple.com/lookup", ["id": "\(album.id)", "entity": "song", "country": country])
        let tracks = data.map(Soundtracks.tracks) ?? []
        trackCache[album.id] = tracks
        return tracks
    }

    private func get(_ base: String, _ query: [String: String]) async -> Data? {
        var components = URLComponents(string: base)
        components?.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
        guard let url = components?.url, let data = try? await HTTP.data(url, timeout: 20) else { return nil }
        return data
    }
}

/// Önizleme çalar: aynı anda tek parça; sayfadan çıkınca susar.
@MainActor
@Observable
final class PreviewPlayer {
    static let shared = PreviewPlayer()
    private(set) var playing: Int?
    @ObservationIgnored private var player: AVPlayer?
    @ObservationIgnored private var observer: NSObjectProtocol?

    func toggle(_ track: SoundtrackTrack) {
        if playing == track.id { stop(); return }
        guard let url = track.previewUrl else { return }
        stop()
        let item = AVPlayerItem(url: url)
        let player = AVPlayer(playerItem: item)
        observer = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.stop() }
        }
        self.player = player
        playing = track.id
        player.play()
    }

    func stop() {
        player?.pause()
        player = nil
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
        playing = nil
    }
}

/// Yapım sayfasında müzikler (Android `TitleMusicSection`): albüm seçimi, Apple Music bağlantısı, parçalar ve 30 sn önizleme.
struct SoundtrackSection: View {
    let detail: TMDBDetail
    let type: MediaType
    let title: String
    @Environment(\.openURL) private var openURL
    private var preview = PreviewPlayer.shared
    @State private var albums: [(album: SoundtrackAlbum, country: String)] = []
    @State private var selected = 0
    @State private var tracks: [SoundtrackTrack] = []
    @State private var showAll = false

    init(detail: TMDBDetail, type: MediaType, title: String) {
        self.detail = detail
        self.type = type
        self.title = title
    }

    private static let collapsed = 8

    var body: some View {
        Group {
            if albums.indices.contains(selected) {
                let album = albums[selected].album
                VStack(alignment: .leading, spacing: 12) {
                    SectionTitle(text: L.soundtrackTitle, inset: false)
                    if albums.count > 1 {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(Array(albums.enumerated()), id: \.offset) { index, entry in
                                    Button { select(index) } label: {
                                        Text(entry.album.name).font(Theme.body(13)).lineLimit(1).frame(maxWidth: 220)
                                            .padding(.horizontal, 12).padding(.vertical, 7)
                                            .background(index == selected ? Theme.accent : Theme.surfaceHigh, in: Capsule())
                                            .foregroundStyle(index == selected ? Theme.onAccent : Theme.text)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    HStack(spacing: 14) {
                        RemoteImage(url: album.artwork) { $0.resizable().aspectRatio(contentMode: .fill) } placeholder: {
                            ZStack { Theme.surfaceHigh; Image(systemName: "music.note").foregroundStyle(Theme.textSecondary) }
                        }
                        .frame(width: PosterSize.mac(96), height: PosterSize.mac(96))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        VStack(alignment: .leading, spacing: 4) {
                            Text(album.name).font(Theme.body(16).weight(.semibold)).foregroundStyle(Theme.text).lineLimit(2)
                            Text([album.artist.isEmpty ? nil : album.artist, album.year.map(String.init)].compactMap { $0 }.joined(separator: " · "))
                                .font(Theme.body(13)).foregroundStyle(Theme.textSecondary)
                            if let url = album.url {
                                Button { openURL(url) } label: { Label(L.soundtrackOpenApple, systemImage: "arrow.up.right.square") }
                                    .font(Theme.body(13).weight(.semibold)).foregroundStyle(Theme.accent)
                            }
                        }
                    }
                    ForEach(showAll ? tracks : Array(tracks.prefix(Self.collapsed))) { track in trackRow(track) }
                    if tracks.count > Self.collapsed && !showAll {
                        Button(L.soundtrackShowAll(tracks.count)) { showAll = true }.font(Theme.body(13).weight(.semibold)).foregroundStyle(Theme.accent)
                    }
                    Text(L.soundtrackCredit).font(Theme.body(11)).foregroundStyle(Theme.textSecondary)
                }
            } else {
                Color.clear.frame(height: 0)
            }
        }
        .task(id: detail.id) { await load() }
        .onDisappear { preview.stop() }
    }

    private func trackRow(_ track: SoundtrackTrack) -> some View {
        let playing = preview.playing == track.id
        return HStack(spacing: 12) {
            Button { preview.toggle(track) } label: {
                Image(systemName: playing ? "stop.fill" : "play.fill")
                    .font(.system(size: Theme.s(13)))
                    .frame(width: 32, height: 32)
                    .background(playing ? Theme.accent : Theme.surfaceHigh, in: Circle())
                    .foregroundStyle(playing ? Theme.onAccent : Theme.text)
            }
            .buttonStyle(.plain)
            .disabled(track.previewUrl == nil)
            .accessibilityLabel(playing ? L.soundtrackStop : L.soundtrackPreview)
            VStack(alignment: .leading, spacing: 1) {
                Text(track.name).font(Theme.body(14)).foregroundStyle(Theme.text).lineLimit(1)
                Text(track.artist).font(Theme.body(12)).foregroundStyle(Theme.textSecondary).lineLimit(1)
            }
            Spacer(minLength: 4)
            if let ms = track.durationMs { Text(clockText(ms: Int64(ms))).font(Theme.mono(11)).foregroundStyle(Theme.textSecondary) }
        }
    }

    private func select(_ index: Int) {
        selected = index
        showAll = false
        Task {
            let entry = albums[index]
            tracks = await SoundtrackClient.shared.tracks(entry.album, country: entry.country)
        }
    }

    private func load() async {
        let original = type == .movie ? (detail.originalTitle ?? detail.originalName) : (detail.originalName ?? detail.originalTitle)
        albums = await SoundtrackClient.shared.albums(key: "\(type.rawValue):\(detail.id)", title: title, originalTitle: original, year: detail.year)
        if !albums.isEmpty { select(0) }
    }
}
