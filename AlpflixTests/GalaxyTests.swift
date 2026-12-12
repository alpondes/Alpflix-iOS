import Foundation
import Testing
@testable import Alpflix

/// Galaksi, kartlar ve gazete (Aşama 7.14; Android `GalaxyTest`, `CardsTest`, `GazetteTest` ile aynı kurallar).
struct GalaxyTests {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()

    private func at(_ day: Int, _ month: Int = 3) -> Date { calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: 21))! }

    private func watched(_ id: Int, _ genre: Int, _ day: Int, rewatched: Bool = false, year: Int = 2000) -> WatchedTitle {
        WatchedTitle(key: "movie:\(id)", id: id, mediaType: "movie", title: "Film \(id)", year: year, poster: nil, genres: [genre], countries: ["US"],
                     minutes: 120, firstWatchedAt: at(day), lastWatchedAt: at(day), rewatched: rewatched)
    }

    private var profiles: [String: TitleProfile] {
        let director = FactPerson(id: 7, name: "Yönetmen", director: true)
        let rec = FactRec(id: 99, mediaType: "movie", title: "Önerilen", year: 1975, genres: [18])
        return [
            "movie:1": TitleProfile(key: "movie:1", title: "Film 1", voteCount: 20_000, people: [director], recommendations: [rec]),
            "movie:2": TitleProfile(key: "movie:2", title: "Film 2", voteCount: 40, people: [director], recommendations: [rec, FactRec(id: 1, mediaType: "movie", title: "Film 1")]),
            "movie:3": TitleProfile(key: "movie:3", title: "Film 3", voteCount: 500, people: [], recommendations: []),
        ]
    }

    @Test func galaksi() {
        let list = [watched(1, 18, 1), watched(2, 18, 2), watched(3, 28, 3)]
        let map = Galaxy.build(list, profiles)
        #expect(map.watchedCount == 3)
        #expect(map.fogCount == 1) // izlenmiş Film 1 sis olmaz
        #expect(map.stars.first { $0.fog }?.links == 2)
        #expect(map.clusters.first?.genre == 18) // en kalabalık küme önce
        #expect(map.constellations.count == 1 && map.constellations[0].director)
        #expect(abs(map.explored - 0.75) < 0.0001)
        #expect(Galaxy.starRadius(0) == 3)
        let first = map.stars[0]
        #expect(Galaxy.starAt(map, x: first.x + 1, y: first.y, maxDistance: 5) == 0)
        let exp = Expeditions.available(map, taken: [])
        #expect(exp.contains { $0.kind == .brightStar && $0.targets == ["movie:99"] })
        #expect(exp.contains { $0.kind == .constellation && $0.subjectId == 7 })
    }

    @Test func kartlar() {
        #expect(Cards.rarity(voteCount: 12_000, mediaType: "movie") == .common)
        #expect(Cards.rarity(voteCount: 600, mediaType: "tv") == .uncommon) // dizide ×4
        #expect(Cards.rarity(voteCount: 10, mediaType: "movie") == .legendary)
        let cards = Cards.collection([watched(2, 18, 2, rewatched: true, year: 1994), watched(1, 18, 1, year: 1999)], profiles)
        #expect(cards.map(\.id) == [1, 2])
        #expect(cards[0].number == 1)
        #expect(cards[1].shiny)
        #expect(cards[1].rarity == .legendary) // 40 oy
        let albums = Cards.albums(cards)
        #expect(albums.first?.kind == .decade && albums.first?.key == "1990" && albums.first?.cards.count == 2)
        #expect(albums.contains { $0.kind == .genre && $0.key == "18" })
        let pool = (1...10).map { FactRec(id: $0, mediaType: "movie", title: "\($0)") }
        let pack = Cards.pack(weekId: 202650, pool: pool)
        #expect(pack.count == Cards.packSize)
        #expect(pack == Cards.pack(weekId: 202650, pool: pool))
    }

    @Test func gazete() {
        let records = [
            AchievementRecord(tmdbId: 5, type: .tv, season: 1, episode: 1, watchedAt: at(2), minutes: 45, year: nil, runtime: nil, genreIds: [], countries: ["KR"], language: "ko"),
            AchievementRecord(tmdbId: 5, type: .tv, season: 1, episode: 2, watchedAt: at(3), minutes: 45, year: nil, runtime: nil, genreIds: [], countries: ["KR"], language: "ko"),
            AchievementRecord(tmdbId: 9, type: .movie, season: nil, episode: nil, watchedAt: at(4), minutes: 100, year: 2000, runtime: 100, genreIds: [], countries: ["US"], language: "en"),
            AchievementRecord(tmdbId: 9, type: .movie, season: nil, episode: nil, watchedAt: at(20, 2), minutes: 100, year: 2000, runtime: 100, genreIds: [], countries: ["US"], language: "en"),
        ]
        let facts = WatchFact.of(records, calendar: calendar)
        let week = CalendarMath.weekStart(at(2), calendar: calendar) // 2 Mart 2026 pazartesi
        let s = Gazette.summary(facts, weekStart: week, titles: [:], calendar: calendar)
        #expect(s.minutes == 190)
        #expect(s.movies == 1 && s.episodes == 2)
        #expect(s.headline?.id == 9)
        #expect(s.newCountries == ["KR"])
        #expect(s.issue == 3) // ilk izleme 16 Şubat haftasında
        let recs = Gazette.recommendations(recentKeys: ["movie:2", "movie:1"], profiles: profiles, exclude: ["movie:1"])
        #expect(recs.first?.rec.id == 99)
        #expect(recs.first?.because == "Film 2")
        #expect(!recs.contains { $0.rec.id == 1 })
        #expect(Gazette.classic([FactRec(id: 99, mediaType: "movie", title: "Eski", year: 1975)], exclude: [], weekStart: week)?.id == 99)
    }
}
