import Foundation
import Observation

/// Haberler ve son görülen durumlar; profil başına ayrı dosya (`<profil>.news.json`, Application Support).
@MainActor
@Observable
final class NewsStore {
    static let shared = NewsStore()

    private struct Disk: Codable {
        var items: [NewsItem] = []
        var shows: [String: ShowSnapshot] = [:]
        var people: [Int: [String]] = [:]
        var peopleCheckedAt: [Int: Date] = [:]
    }

    private(set) var items: [NewsItem] = []
    var unread: Int { items.filter { !$0.read }.count }
    @ObservationIgnored private var disk = Disk()
    @ObservationIgnored private var fileName = ""
    @ObservationIgnored private var running = false

    private static let showRecheck: TimeInterval = 12 * 3600
    private static let personRecheck: TimeInterval = 24 * 3600

    /// Profilin dosyasını okur (profil değişince yeniden).
    func load(for store: LibraryStore) {
        let name = store.dataFileName.replacingOccurrences(of: ".json", with: "") + ".news.json"
        guard name != fileName else { return }
        fileName = name
        if let data = try? Data(contentsOf: LibraryStore.fileURL(name)), let d = try? JSONDecoder().decode(Disk.self, from: data) {
            disk = d
        } else {
            disk = Disk()
        }
        items = disk.items
    }

    private func save() {
        disk.items = items
        guard let data = try? JSONEncoder().encode(disk) else { return }
        try? data.write(to: LibraryStore.fileURL(fileName), options: .atomic)
    }

    func markRead(_ id: String? = nil) {
        for i in items.indices where id == nil || items[i].id == id { items[i].read = true }
        save()
    }

    func clear() {
        items = []
        save()
    }

    /// Takip edilen diziler: izleme kaydı ya da durumu olan, "Bıraktım" olmayan.
    private func trackedSeries(_ store: LibraryStore) -> [MediaRef] {
        var ids = Set(EpisodeCalendar.series(store))
        for t in store.titles.values where t.ref.type == .tv && t.status != nil && t.status != .DROPPED { ids.insert(t.ref.tmdbId) }
        return ids.sorted().compactMap { store.titles["tv:\($0)"]?.ref ?? MediaRef(tmdbId: $0, type: .tv, title: "", posterPath: nil, backdropPath: nil, year: nil) }
    }

    /// Uygulama açılınca: vakti gelen diziler (12 saatte bir) ve kişiler (günde bir), en çok 3 istek aynı anda.
    func refresh(_ store: LibraryStore, now: Date = Date()) async {
        load(for: store)
        guard !running else { return }
        running = true
        defer { running = false }
        let due = trackedSeries(store).filter { ref in
            guard let snap = disk.shows["tv:\(ref.tmdbId)"] else { return true }
            return now.timeIntervalSince(snap.checkedAt) > Self.showRecheck
        }
        struct Checked: Sendable {
            let key: String
            let snapshot: ShowSnapshot
            let title: String
            let poster: String?
        }
        let results: [Checked?] = await due.concurrentMap(limit: 3) { ref in
            guard let d = try? await TMDBClient.shared.detail(.tv, ref.tmdbId) else { return nil }
            let snap = ShowNews.snapshot(
                status: d.status,
                seasons: (d.seasons ?? []).map { ($0.seasonNumber, $0.airDate) },
                next: d.nextEpisodeToAir.map { ($0.seasonNumber, $0.episodeNumber, $0.airDate) },
                now: now
            )
            return Checked(key: "tv:\(ref.tmdbId)", snapshot: snap, title: d.displayTitle, poster: d.posterPath ?? ref.posterPath)
        }
        var news: [NewsItem] = []
        for case let c? in results {
            news += ShowNews.diff(key: c.key, title: c.title, poster: c.poster, previous: disk.shows[c.key], current: c.snapshot, now: now)
            disk.shows[c.key] = c.snapshot
        }
        for person in store.followingPeople where now.timeIntervalSince(disk.peopleCheckedAt[person.id] ?? .distantPast) > Self.personRecheck {
            guard let p = try? await TMDBClient.shared.person(person.id) else { continue }
            let credits = ShowNews.projectCredits(p.combinedCredits)
            let known = disk.people[person.id].map(Set.init)
            news += ShowNews.newProjects(personId: person.id, personName: p.name, known: known, credits: credits, now: now)
            disk.people[person.id] = credits.map(\.key)
            disk.peopleCheckedAt[person.id] = now
        }
        items = ShowNews.merge(items, news)
        save()
    }
}
