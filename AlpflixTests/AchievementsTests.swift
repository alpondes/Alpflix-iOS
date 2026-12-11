import Foundation
import Testing
@testable import Alpflix

/// Başarımlar (Aşama 7.10). Rastgele sıralama vektörleri Android'deki Kotlin `Random(seed).shuffled` ile doğrulandı.
struct AchievementsTests {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()

    @Test func kotlinRastgeleAyni() {
        let s = { (seed: Int32) in Array(KotlinRandom.shuffled(Array(0..<44), seed: seed).prefix(24)) }
        #expect(s(202612) == [42, 19, 35, 15, 14, 7, 16, 8, 39, 17, 26, 29, 36, 0, 33, 1, 21, 38, 10, 11, 12, 23, 27, 5])
        #expect(s(7) == [12, 3, 23, 17, 0, 27, 6, 39, 43, 2, 11, 14, 32, 19, 1, 29, 28, 16, 42, 36, 26, 20, 7, 5])
        #expect(s(-5) == [41, 36, 18, 43, 40, 1, 11, 29, 31, 14, 25, 42, 39, 33, 7, 2, 10, 6, 4, 16, 30, 13, 35, 37])
    }

    @Test func bingoVeGorevlerAndroidleAyni() {
        let keys = Bingo.challenges(year: 2026, month: 12).compactMap { $0?.key }
        #expect(keys == ["short_movie", "in_title", "fantasy", "horror_movie", "history", "new_country", "tr_title", "fr_title", "romance_movie", "mystery", "drama", "ten_days", "scifi", "before_nine", "new_language", "es_title", "y90s_movie", "non_english_movie", "comedy", "monday", "adventure", "weekend_three_hours", "kr_title", "five_episodes_day"])
        #expect(Bingo.challenges(year: 2026, month: 12)[Bingo.freeIndex] == nil)
        #expect(WeeklyQuests.challenges(202650).map(\.key) == ["q_hours_10", "q_weekend_movie", "q_movies_3"])
        #expect(Badges.all.reduce(0) { $0 + $1.tiers.count } > 200)
        #expect(Set(Badges.all.map(\.key)).count == Badges.all.count)
        #expect(Badges.all.allSatisfy { L.badgeTitles[$0.key] != nil })
    }

    private func record(_ id: Int, _ type: MediaType, _ day: Int, hour: Int = 21, season: Int? = nil, episode: Int? = nil,
                        genres: [Int] = [], countries: [String] = [], language: String? = "en", year: Int? = 2000, runtime: Int = 100) -> AchievementRecord {
        AchievementRecord(tmdbId: id, type: type, season: season, episode: episode,
                          watchedAt: calendar.date(from: DateComponents(year: 2026, month: 3, day: day, hour: hour))!,
                          minutes: type == .movie ? runtime : 45, year: year, runtime: type == .movie ? runtime : nil,
                          genreIds: genres, countries: countries, language: language)
    }

    @Test func rozetler() throws {
        let facts = WatchFact.of([
            record(1, .movie, 2, genres: [27], year: 1960),
            record(2, .movie, 2, hour: 23, genres: [27]),
            record(1, .movie, 3), // tekrar izleme
            record(5, .tv, 3, season: 1, episode: 1, countries: ["TR"], language: "tr"),
            record(5, .tv, 4, season: 1, episode: 2, countries: ["TR"], language: "tr"),
        ], calendar: calendar)
        let p = Badges.evaluate(facts)
        func value(_ key: String) -> Int { p.first { $0.family.key == key }?.value ?? -1 }
        #expect(value("movies") == 2)
        #expect(value("rewatch") == 1)
        #expect(value("classics") == 1)
        #expect(value("double_feature") == 1)
        #expect(value("m_horror") == 2)
        #expect(value("episodes") == 2)
        #expect(value("pilots") == 1)
        #expect(value("yerli_dizi") == 2)
        #expect(value("streak") == 3)
        let first = try #require(p.first { $0.id == "movies:1" })
        #expect(first.earned)
        #expect(first.earnedAt == facts[0].record.watchedAt)
    }

    @Test func haftaVeSeri() {
        // 2–8 Mart 2026 tek hafta (pazartesi–pazar).
        let facts = WatchFact.of([record(1, .movie, 2), record(2, .movie, 8)], calendar: calendar)
        #expect(facts[0].week == facts[1].week)
        #expect(facts[0].weekday == 1)
        #expect(facts[1].weekday == 7)
        #expect(FactMath.longestWeeklyStreak(facts) == 1)
    }

    @Test func turnuva() {
        var t = Tournament.start([1, 2, 3])
        #expect(t.match! == (1, 2))
        t = t.choose(2)
        #expect(t.round == 2)
        #expect(t.isFinal)
        t = t.choose(3)
        #expect(t.winner == 3)
        #expect(Tournament.start([9]).winner == 9)
    }
}
