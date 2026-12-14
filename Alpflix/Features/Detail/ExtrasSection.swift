import SwiftUI

/// Ekstralar (Aşama 8.7): TMDB videolarından kamera arkası, yapım, hatalı çekimler, klipler (silinmiş sahneler
/// dahil) ve açılış jeneriği. Fragmanlar yapım sayfasındaki "Fragman" düğmesinde kalır. Yalnız YouTube; oynatma resmî
/// gömme oynatıcısında (akış ayıklama yok), gömmesi kapalıysa YouTube'da açılır.
enum Extras {
    static let order = ["Behind the Scenes", "Featurette", "Bloopers", "Clip", "Opening Credits"]
    static let limit = 20

    static func pick(_ videos: [TMDBVideo]) -> [TMDBVideo] {
        var seen = Set<String>()
        let usable = videos.filter { v in
            v.site == "YouTube" && !v.key.trimmingCharacters(in: .whitespaces).isEmpty
                && order.contains(v.type ?? "") && seen.insert(v.key).inserted
        }
        func rank(_ v: TMDBVideo) -> (Int, Int, Int) {
            (order.firstIndex(of: v.type ?? "") ?? order.count, v.iso6391 == "tr" ? 0 : 1, (v.official ?? false) ? 0 : 1)
        }
        // Sıralama kararlı: aynı derecede TMDB sırası korunur.
        let sorted = usable.enumerated().sorted { a, b in
            let ra = rank(a.element), rb = rank(b.element)
            return ra != rb ? ra < rb : a.offset < b.offset
        }
        return Array(sorted.map(\.element).prefix(limit))
    }

    /// "Deleted Scene" adlı klipler silinmiş sahne olarak etiketlenir.
    static func label(_ video: TMDBVideo) -> String {
        if video.type == "Clip", (video.name ?? "").lowercased().contains("deleted") { return L.extrasDeleted }
        if video.type == "Featurette" { return L.extrasFeaturette }
        return Shorts.typeLabel(video.type ?? "")
    }

    static func thumbnail(_ key: String) -> URL? { URL(string: "https://i.ytimg.com/vi/\(key)/mqdefault.jpg") }
    static func watchURL(_ key: String) -> URL? { URL(string: "https://www.youtube.com/watch?v=\(key)") }
}

extension TMDBVideo: Identifiable {
    var id: String { key }
}

struct ExtrasSection: View {
    let detail: TMDBDetail
    @State private var playing: TMDBVideo?

    var body: some View {
        let videos = Extras.pick(detail.videos?.results ?? [])
        if !videos.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(text: L.extrasTitle, inset: false)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(videos) { video in
                            Button { playing = video } label: { card(video) }
                                .buttonStyle(.plain)
                        }
                    }
                }
            }
            .sheet(item: $playing) { video in
                ExtraPlayerSheet(video: video)
                    .presentationDetents([.medium, .large])
                    .presentationBackground(Theme.background)
            }
        }
    }

    private func card(_ video: TMDBVideo) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack {
                RemoteImage(url: Extras.thumbnail(video.key)) { $0.resizable().aspectRatio(contentMode: .fill) } placeholder: {
                    Theme.surfaceHigh
                }
                Image(systemName: "play.fill")
                    .font(.system(size: Theme.s(16), weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .padding(10)
                    .background(Theme.background.opacity(0.7), in: Circle())
            }
            .frame(width: PosterSize.mac(208), height: PosterSize.mac(117))
            .clipShape(RoundedRectangle(cornerRadius: Theme.posterRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.posterRadius, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
            Text(Extras.label(video).uppercaseTr).font(Theme.mono(10)).foregroundStyle(Theme.accent)
            Text(video.name ?? "").font(Theme.body(13)).foregroundStyle(Theme.text).lineLimit(2).frame(width: 208, alignment: .leading)
        }
    }
}

/// Ekstrayı resmî gömme oynatıcısında oynatır; gömmesi kapalıysa YouTube'da açar.
struct ExtraPlayerSheet: View {
    let video: TMDBVideo
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss
    @State private var failed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if failed {
                Text(L.extrasEmbedOff).font(Theme.body(14)).foregroundStyle(Theme.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: 120)
            } else {
                YouTubeEmbed(pick: ShortPick(key: video.key, type: video.type ?? "", start: 0, end: nil),
                             muted: false, playing: true, controls: true, loop: false) { failed = true }
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            Text(Extras.label(video).uppercaseTr).font(Theme.mono(11)).foregroundStyle(Theme.accent)
            Text(video.name ?? "").font(Theme.title(18)).foregroundStyle(Theme.text)
            if let url = Extras.watchURL(video.key) {
                Button { openURL(url); dismiss() } label: { Label(L.extrasOpenYouTube, systemImage: "arrow.up.right.square") }
                    .font(Theme.body(14).weight(.semibold)).foregroundStyle(Theme.accent)
            }
            Spacer(minLength: 0)
        }
        .padding(Theme.gutter)
    }
}
