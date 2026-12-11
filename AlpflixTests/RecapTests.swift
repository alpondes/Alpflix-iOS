import Foundation
import Testing
@testable import Alpflix

/// Wrapped hesabı (Android `RecapTest` ile aynı vektörler; 3.0).
struct RecapTests {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        c.firstWeekday = 2
        return c
    }()

    private func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 21) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    private var events: [RecapEvent] {
        [
            RecapEvent(type: .tv, tmdbId: 1, season: 1, episode: 1, at: at(2025, 12, 30)),
            RecapEvent(type: .tv, tmdbId: 1, season: 1, episode: 2, at: at(2026, 3, 2)),
            RecapEvent(type: .tv, tmdbId: 1, season: 1, episode: 3, at: at(2026, 3, 2, 22)),
            RecapEvent(type: .tv, tmdbId: 1, season: 1, episode: 4, at: at(2026, 3, 2, 23)),
            RecapEvent(type: .tv, tmdbId: 2, season: 1, episode: 1, at: at(2026, 3, 3)),
            RecapEvent(type: .tv, tmdbId: 2, season: 1, episode: 2, at: at(2026, 3, 4)),
            RecapEvent(type: .movie, tmdbId: 10, season: nil, episode: nil, at: at(2026, 3, 7)),
            RecapEvent(type: .movie, tmdbId: 10, season: nil, episode: nil, at: at(2026, 6, 7)),
            RecapEvent(type: .movie, tmdbId: 11, season: nil, episode: nil, at: at(2026, 6, 8)),
        ]
    }

    private func title(_ key: String) -> MediaRef? {
        let parts = key.split(separator: ":")
        let type: MediaType = parts[0] == "tv" ? .tv : .movie
        let id = Int(parts[1])!
        return MediaRef(tmdbId: id, type: type, title: type == .tv ? "Dizi \(id)" : "Film \(id)", posterPath: "/\(id).jpg")
    }

    private func facts(_ key: String) -> TitleFacts? {
        switch key {
        case "tv:1", "tv:2": return TitleFacts(minutes: 45, genres: ["Dram"])
        case "movie:10": return TitleFacts(minutes: 120, genres: ["Aksiyon"])
        case "movie:11": return TitleFacts(minutes: 120, genres: ["Dram"])
        default: return nil
        }
    }

    private func build(_ period: RecapPeriod, people: [String: TitlePeople] = [:]) -> Recap {
        Recaps.build(events: events, period: period, calendar: calendar, title: title, facts: facts, people: people)
    }

    @Test func yilOzeti() {
        let r = build(RecapPeriod(year: 2026))
        #expect(r.episodes == 5)
        #expect(r.movies == 3)
        #expect(r.minutes == 5 * 45 + 3 * 120)
        #expect(r.shows == 2)
        #expect(r.topShows.map(\.ref.tmdbId) == [1, 2])
        #expect(r.topShows.first?.count == 3)
        #expect(r.movieList.map(\.ref.tmdbId) == [10, 11])
        #expect(r.newShows == 1)
    }

    @Test func maratonSeriGun() {
        let r = build(RecapPeriod(year: 2026))
        #expect(r.marathon?.day == calendar.startOfDay(for: at(2026, 3, 2)))
        #expect(r.marathon?.episodes == 3)
        #expect(r.marathon?.title == "Dizi 1")
        #expect(r.longestStreak == 3)
        #expect(r.activeDays == 6)
        #expect(r.busiestWeekday == 1) // 2 Mart 2026 Pazartesi
    }

    @Test func turler() {
        let r = build(RecapPeriod(year: 2026))
        #expect(r.topGenres.first?.name == "Dram")
        #expect(r.topGenres.first?.minutes == 345)
    }

    @Test func ayVeTumZamanlar() {
        #expect(build(RecapPeriod(year: 2026, month: 3)).episodes == 5)
        #expect(build(RecapPeriod(year: 2026, month: 3)).movies == 1)
        let all = build(RecapPeriod())
        #expect(all.episodes == 6)
        #expect(all.newShows == 2)
        let empty = build(RecapPeriod(year: 2024))
        #expect(empty.isEmpty)
        #expect(empty.marathon == nil)
        #expect(empty.busiestWeekday == nil)
    }

    @Test func kisiler() {
        let a = TitlePeople.Person(id: 1, name: "Oyuncu A", profilePath: nil)
        let b = TitlePeople.Person(id: 2, name: "Oyuncu B", profilePath: nil)
        let d = TitlePeople.Person(id: 9, name: "Yönetmen", profilePath: nil)
        let r = build(RecapPeriod(year: 2026), people: [
            "tv:1": TitlePeople(cast: [a, b], makers: []),
            "tv:2": TitlePeople(cast: [a], makers: []),
            "movie:10": TitlePeople(cast: [b], makers: [d]),
        ])
        #expect(r.actors.map(\.id) == [1, 2])
        #expect(r.actors.first?.roles == ["Dizi 1", "Dizi 2"])
        #expect(r.creators.map(\.id) == [9])
    }

    @Test func karsilastirma() {
        #expect(Recaps.comparison(minutes: 60 * 60) == .days(25))
        #expect(Recaps.comparison(minutes: 22 * 60) == .flights(2))
        #expect(Recaps.comparison(minutes: 5 * 60) == .trains(1))
        #expect(Recaps.comparison(minutes: 90) == .halves(3))
        #expect(Recaps.comparison(minutes: 30) == .start)
    }
}

/// Dizi bitiş kartı (Aşama 7.7; Android `SeriesFinish` ile aynı).
struct SeriesFinishTests {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()

    private func ep(_ s: Int, _ e: Int, _ day: Int, _ hour: Int = 21) -> WatchEvent {
        WatchEvent(tmdbId: 7, type: .tv, season: s, episode: e, watchedAt: calendar.date(from: DateComponents(year: 2026, month: 3, day: day, hour: hour))!)
    }

    @Test func sayilar() throws {
        let events = [ep(1, 1, 1), ep(1, 2, 1, 22), ep(1, 3, 1, 23), ep(2, 1, 4), ep(1, 1, 5)] // son kayıt tekrar izleme
        let f = try #require(SeriesFinish.of(events, episodeMinutes: 45, calendar: calendar))
        #expect(f.episodes == 4)
        #expect(f.minutes == 5 * 45)
        #expect(f.days == 5)
        #expect(f.bestDay == 3)
        #expect(f.seasons == 2)
        #expect(SeriesFinish.of([], episodeMinutes: 45, calendar: calendar) == nil)
    }

    @Test func tamamlandiMi() {
        let watched: Set<EpisodeRef> = [EpisodeRef(season: 1, episode: 1), EpisodeRef(season: 1, episode: 2), EpisodeRef(season: 2, episode: 1)]
        #expect(SeriesFinish.isComplete(watched: watched, episodeCounts: [0: 3, 1: 2, 2: 1]))
        #expect(!SeriesFinish.isComplete(watched: watched, episodeCounts: [1: 3, 2: 1]))
        #expect(!SeriesFinish.isComplete(watched: watched, episodeCounts: [0: 2]))
    }
}
