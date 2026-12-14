import SwiftUI

/// Serideki bir film: çıkış günü ("yyyy-MM-dd"; duyurulmuş olanlarda nil).
struct SeriesPart: Hashable, Identifiable, Sendable {
    let ref: MediaRef
    let releaseDate: String?

    var id: Int { ref.tmdbId }
}

/// Filmin serisi (TMDB koleksiyonu), Alptrack'teki gibi: yayın sırası, izlenenler, sıradaki film.
struct FilmSeries: Hashable {
    let id: Int
    let name: String
    let parts: [SeriesPart]

    /// Yayın sırası; tarihsizler (duyurulmuş) sonda, kendi aralarında TMDB sırası korunur.
    static func releaseOrder(_ parts: [SeriesPart]) -> [SeriesPart] {
        parts.enumerated().sorted { a, b in
            switch (a.element.releaseDate, b.element.releaseDate) {
            case let (x?, y?): return x == y ? a.offset < b.offset : x < y
            case (nil, nil): return a.offset < b.offset
            case (nil, _): return false
            case (_, nil): return true
            }
        }
        .map(\.element)
    }

    static func isReleased(_ part: SeriesPart, today: String) -> Bool {
        guard let date = part.releaseDate else { return false }
        return date <= today
    }

    /// Çıkmış filmler, izlenen sayısı, sıradaki (çıkmış ve izlenmemiş ilk film) ve listede olmayan çıkmışlar.
    struct Progress: Equatable {
        let released: [SeriesPart]
        let watched: Int
        let next: SeriesPart?
        let untracked: [SeriesPart]

        var finished: Bool { next == nil && !released.isEmpty }
    }

    func progress(today: String, isWatched: (Int) -> Bool, isTracked: (Int) -> Bool) -> Progress {
        let released = parts.filter { Self.isReleased($0, today: today) }
        return Progress(
            released: released,
            watched: released.filter { isWatched($0.ref.tmdbId) }.count,
            next: released.first { !isWatched($0.ref.tmdbId) },
            untracked: released.filter { !isTracked($0.ref.tmdbId) }
        )
    }

    static func today(_ date: Date = Date()) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}

/// Film sayfasında seri: yayın sırasıyla numaralı afişler, izlendi işareti, sıradaki film, çıkmamışlar "Yakında",
/// "Kalanları listeye ekle". En az iki filmli serilerde görünür.
struct SeriesSection: View {
    let collectionId: Int
    let currentId: Int
    @Environment(LibraryStore.self) private var store
    @State private var series: FilmSeries?

    var body: some View {
        ZStack {
            if let series, series.parts.count >= 2 {
                content(series)
            } else {
                Color.clear.frame(height: 0)
            }
        }
        .task(id: collectionId) { series = try? await TMDBClient.shared.collection(collectionId) }
    }

    private func isWatched(_ id: Int) -> Bool { store.isMovieWatched(id) }

    private func isTracked(_ id: Int) -> Bool {
        store.status(MediaRef(tmdbId: id, type: .movie, title: "")) != nil
    }

    private func content(_ series: FilmSeries) -> some View {
        let today = FilmSeries.today()
        let progress = series.progress(today: today, isWatched: isWatched, isTracked: isTracked)
        return VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Label(series.name, systemImage: "square.stack")
                    .font(Theme.title(20))
                    .foregroundStyle(Theme.text)
                    .lineLimit(2)
                summary(series, progress)
                if !progress.released.isEmpty {
                    ProgressView(value: Double(progress.watched), total: Double(progress.released.count))
                        .tint(Theme.accent)
                        .frame(maxWidth: 280)
                }
                if !progress.untracked.isEmpty {
                    Button {
                        for part in progress.untracked { store.setStatus(part.ref, .PLAN_TO_WATCH) }
                    } label: {
                        Label(L.seriesAddRest(progress.untracked.count), systemImage: "bookmark")
                            .font(Theme.body(13).weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Theme.surfaceHigh, in: Capsule())
                            .foregroundStyle(Theme.text)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 4)
                }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(Array(series.parts.enumerated()), id: \.element.id) { index, part in
                        NavigationLink(value: part.ref) {
                            card(part, number: index + 1, today: today, next: progress.next?.id == part.id)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(16)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Theme.text.opacity(0.08), lineWidth: 1))
    }

    @ViewBuilder
    private func summary(_ series: FilmSeries, _ progress: FilmSeries.Progress) -> some View {
        let base = L.seriesSummary(series.parts.count, progress.watched, progress.released.count)
        if let next = progress.next {
            HStack(spacing: 4) {
                Text(base + " · " + L.seriesNext)
                NavigationLink(value: next.ref) {
                    Text(next.ref.title).foregroundStyle(Theme.accent).lineLimit(1)
                }
                .buttonStyle(.plain)
            }
            .font(Theme.body(13))
            .foregroundStyle(Theme.textSecondary)
        } else {
            HStack(spacing: 4) {
                Text(base).foregroundStyle(Theme.textSecondary)
                if progress.finished {
                    Text("· " + L.seriesFinished).foregroundStyle(Theme.accent)
                }
            }
            .font(Theme.body(13))
        }
    }

    private func card(_ part: SeriesPart, number: Int, today: String, next: Bool) -> some View {
        let current = part.id == currentId
        let released = FilmSeries.isReleased(part, today: today)
        let watched = isWatched(part.id)
        return VStack(alignment: .leading, spacing: 6) {
            RemoteImage(url: TMDBImage.poster(part.ref.posterPath, size: "w185")) { image in
                image.resizable().aspectRatio(contentMode: .fill)
            } placeholder: {
                Theme.surfaceHigh
            }
            .frame(width: PosterSize.series, height: PosterSize.series * 1.5)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(alignment: .topLeading) {
                Text("\(number)")
                    .font(Theme.mono(11).weight(.bold))
                    .foregroundStyle(Theme.text)
                    .frame(width: 24, height: 24)
                    .background(Theme.background.opacity(0.75), in: Circle())
                    .padding(6)
            }
            .overlay(alignment: .topTrailing) {
                if watched {
                    Image(systemName: "checkmark")
                        .font(.system(size: Theme.s(11), weight: .bold))
                        .foregroundStyle(Theme.onAccent)
                        .frame(width: 24, height: 24)
                        .background(Theme.accent, in: Circle())
                        .padding(6)
                        .accessibilityLabel(L.seriesWatched)
                }
            }
            .overlay(alignment: .bottomLeading) {
                if next || !released {
                    Text(next ? L.seriesNextBadge : L.seriesSoonBadge)
                        .font(Theme.mono(9).weight(.bold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(next ? Theme.accent : Theme.background.opacity(0.75), in: RoundedRectangle(cornerRadius: 5))
                        .foregroundStyle(next ? Theme.onAccent : Theme.text)
                        .padding(6)
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(current ? Theme.accent : (next ? Theme.accent.opacity(0.5) : Theme.text.opacity(0.1)), lineWidth: current ? 2 : 1)
            )
            Text(part.ref.title)
                .font(Theme.body(12).weight(.semibold))
                .foregroundStyle(current ? Theme.accent : Theme.text)
                .lineLimit(1)
            Text(part.releaseDate.map { String($0.prefix(4)) } ?? L.seriesNoDate)
                .font(Theme.mono(11))
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(width: PosterSize.series, alignment: .leading)
        .opacity(released ? 1 : 0.6)
    }
}
