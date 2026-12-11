import SwiftUI

/// Keşfet kartında basılı tutunca fragman önizlemesi (Aşama 8.6): yapımın TMDB fragmanı resmî YouTube gömme
/// oynatıcısında (`YouTubeEmbed`, akış ayıklama yok) sessiz oynar; fragman yoksa ya da gömmesi kapalıysa
/// geniş görsel ve özet kalır. Kısa menü: İzleyeceklerime ekle, İlgilenmiyorum.
struct TrailerPreviewMenu: ViewModifier {
    let ref: MediaRef
    let enabled: Bool
    @Environment(LibraryStore.self) private var store

    func body(content: Content) -> some View {
        if enabled {
            content.contextMenu {
                Button { store.setStatus(ref, .PLAN_TO_WATCH) } label: { Label(L.shortsWatchlist, systemImage: "bookmark") }
                Button { store.setHidden(ref, true) } label: { Label(L.notInterested, systemImage: "eye.slash") }
            } preview: {
                TrailerPreview(ref: ref)
            }
        } else {
            content
        }
    }
}

struct TrailerPreview: View {
    let ref: MediaRef
    @State private var detail: TMDBDetail?
    @State private var embedFailed = false

    /// Fragmanın açılış logolarını atlar.
    static let start = 4

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                BackdropImage(url: TMDBImage.backdrop(detail?.backdropPath ?? ref.backdropPath), height: 180)
                if let key = detail?.trailerKey, !embedFailed {
                    YouTubeEmbed(pick: ShortPick(key: key, type: "Trailer", start: Self.start, end: nil), muted: true, playing: true) {
                        embedFailed = true
                    }
                }
            }
            .frame(width: 320, height: 180)
            .clipped()
            VStack(alignment: .leading, spacing: 4) {
                Text(ref.title).font(Theme.title(17)).foregroundStyle(Theme.text).lineLimit(1)
                if let overview = detail?.overview, !overview.isEmpty {
                    Text(overview).font(Theme.body(13)).foregroundStyle(Theme.textSecondary).lineLimit(3)
                } else if detail != nil, detail?.trailerKey == nil {
                    Text(L.trailerNone).font(Theme.body(13)).foregroundStyle(Theme.textSecondary)
                }
            }
            .padding(12)
            .frame(width: 320, alignment: .leading)
        }
        .background(Theme.surface)
        .task { detail = try? await TMDBClient.shared.detail(ref.type, ref.tmdbId) }
    }
}
