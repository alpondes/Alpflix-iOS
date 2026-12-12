import Foundation
import os

/// İzlenen yapımların kalıcı özetleri (Android `TitleFactsRepository`): kart nadirliği, galaksi takımyıldızları ve gazete
/// önerileri buradan. `Application Support/facts/titles.json`; eksikler arka planda (4'er) TMDB'den.
@MainActor
@Observable
final class TitleProfiles {
    static let shared = TitleProfiles()

    private(set) var profiles: [String: TitleProfile] = [:]
    private(set) var progress: (done: Int, total: Int)?

    @ObservationIgnored private var loaded = false
    @ObservationIgnored private var task: Task<Void, Never>?

    private static let file: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("facts", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("titles.json")
    }()

    /// İzlenen yapımlar (kayıtlar + yapım bilgisi).
    static func watched(_ store: LibraryStore) -> (titles: [WatchedTitle], records: [AchievementRecord]) {
        let records = store.events.map { e -> AchievementRecord in
            let f = store.facts("\(e.type.rawValue):\(e.tmdbId)")
            return AchievementRecord(
                tmdbId: e.tmdbId, type: e.type, season: e.season, episode: e.episode, watchedAt: e.watchedAt,
                minutes: f?.minutes ?? (e.type == .movie ? 105 : 42), year: f?.year, runtime: e.type == .movie ? f?.minutes : nil,
                genreIds: f?.genreIds ?? [], countries: f?.countries ?? [], language: f?.language
            )
        }
        let refs = store.titles.mapValues(\.ref)
        return (WatchedTitles.of(records, titles: refs), records)
    }

    func start(_ store: LibraryStore) {
        guard task == nil else { return }
        let watched = Self.watched(store).titles
        task = Task {
            load()
            let missing = watched.filter { $0.id > 0 && profiles[$0.key] == nil }
            if !missing.isEmpty {
                progress = (0, missing.count)
                var done = 0
                var start = 0
                while start < missing.count {
                    let batch = Array(missing[start..<min(start + 4, missing.count)])
                    let fetched: [TitleProfile?] = await batch.concurrentMap(limit: 4) { w in await Self.fetch(w) }
                    for p in fetched.compactMap({ $0 }) { profiles[p.key] = p }
                    done += batch.count
                    progress = (done, missing.count)
                    if done % 40 == 0 { save() }
                    start += 4
                }
                save()
                progress = nil
            }
            task = nil
        }
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let data = try? Data(contentsOf: Self.file), let saved = try? JSONDecoder().decode([String: TitleProfile].self, from: data) {
            profiles.merge(saved) { current, _ in current }
        }
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(profiles) else { return }
        do {
            try data.write(to: Self.file, options: .atomic)
        } catch {
            Log.store.error("Yapım özetleri yazılamadı: \(error.localizedDescription, privacy: .public)")
        }
    }

    private nonisolated static func fetch(_ w: WatchedTitle) async -> TitleProfile? {
        let type: MediaType = w.mediaType == "tv" ? .tv : .movie
        guard let d = try? await TMDBClient.shared.detail(type, w.id) else { return nil }
        let title = await TMDBClient.shared.displayTitle(d, type)
        let cast = (d.credits?.cast ?? []).prefix(8).map { FactPerson(id: $0.id, name: $0.name) }
        let makers = type == .tv ? (d.createdBy ?? []) : (d.credits?.crew ?? []).filter { $0.job == "Director" }
        let items = Array((d.recommendations?.results ?? []).prefix(20))
        let genresById = Dictionary(items.map { ($0.id, $0.genreIds ?? []) }, uniquingKeysWith: { a, _ in a })
        let recs = await TMDBClient.shared.names(items, fallback: type)
        let recommendations = recs.map { ref in
            FactRec(id: ref.tmdbId, mediaType: ref.type.rawValue, title: ref.title, year: ref.year, poster: ref.posterPath, genres: genresById[ref.tmdbId] ?? [])
        }
        return TitleProfile(
            key: w.key, title: title, year: d.year, poster: d.posterPath, genres: (d.genres ?? []).map(\.id),
            countries: TitleFacts.of(d, type).countries ?? [], voteCount: d.voteCount ?? 0,
            people: Array(cast) + makers.map { FactPerson(id: $0.id, name: $0.name, director: true) },
            recommendations: recommendations
        )
    }
}
