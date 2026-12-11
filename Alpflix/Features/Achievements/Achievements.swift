import Foundation

// Başarımlar (Aşama 7.10; Android `domain/achievements` ile aynı kurallar): ~220 rozet kademesi, aylık bingo, haftalık
// görevler ve seri, eleme turnuvası. Puan yok; hepsi izleme geçmişinden hesaplanır.

/// Kotlin `kotlin.random.Random(seed)` (XorWow) ve `shuffled`: bingo kartı ve haftalık görevler Android'deki ile aynı çıksın.
struct KotlinRandom {
    private var x: UInt32
    private var y: UInt32
    private var z: UInt32 = 0
    private var w: UInt32 = 0
    private var v: UInt32
    private var addend: UInt32

    init(seed: Int32) {
        let seed1 = UInt32(bitPattern: seed)
        let seed2 = UInt32(bitPattern: seed >> 31)
        x = seed1
        y = seed2
        v = ~seed1
        addend = (seed1 << 10) ^ (seed2 >> 4)
        for _ in 0..<64 { _ = nextInt() }
    }

    mutating func nextInt() -> Int32 {
        var t = x
        t ^= t >> 2
        x = y
        y = z
        z = w
        let v0 = v
        w = v0
        t = (t ^ (t << 1)) ^ v0 ^ (v0 << 4)
        v = t
        addend &+= 362_437
        return Int32(bitPattern: t &+ addend)
    }

    private mutating func nextBits(_ bitCount: Int) -> Int32 {
        let value = UInt32(bitPattern: nextInt())
        guard bitCount > 0 else { return 0 }
        return Int32(bitPattern: value >> UInt32(32 - bitCount))
    }

    /// 0..<n (Kotlin `nextInt(until)`).
    mutating func nextInt(until n: Int32) -> Int32 {
        if n & -n == n { return nextBits(n.trailingZeroBitCount) }
        while true {
            let bits = Int32(bitPattern: UInt32(bitPattern: nextInt()) >> 1)
            let value = bits % n
            if bits &- value &+ (n &- 1) >= 0 { return value }
        }
    }

    static func shuffled<T>(_ items: [T], seed: Int32) -> [T] {
        var random = KotlinRandom(seed: seed)
        var list = items
        var i = list.count - 1
        while i >= 1 {
            let j = Int(random.nextInt(until: Int32(i + 1)))
            list.swapAt(i, j)
            i -= 1
        }
        return list
    }
}

/// Başarımların girdisi: tek izleme ve yapımın bilgileri.
struct AchievementRecord: Hashable {
    let tmdbId: Int
    let type: MediaType
    let season: Int?
    let episode: Int?
    let watchedAt: Date
    let minutes: Int
    let year: Int?
    let runtime: Int?
    let genreIds: [Int]
    let countries: [String]
    let language: String?

    var isMovie: Bool { type == .movie }
}

/// Kayıt ve yerel zamandan türeyen bilgiler (Android `WatchFact`).
struct WatchFact: Hashable {
    let record: AchievementRecord
    /// Yerel gün (gece yarısı).
    let date: Date
    let hour: Int
    let year: Int
    let month: Int
    let day: Int
    /// 1 = Pazartesi … 7 = Pazar.
    let weekday: Int
    /// ISO hafta kimliği: hafta yılı × 100 + hafta.
    let week: Int
    /// Günün sırası (art arda günler için).
    let dayNumber: Int

    var isMovie: Bool { record.isMovie }
    var isWeekend: Bool { weekday >= 6 }
    func hasGenre(_ ids: Int...) -> Bool { record.genreIds.contains { ids.contains($0) } }
    func fromCountry(_ code: String) -> Bool { record.countries.contains(code) }
    var isTurkish: Bool { fromCountry("TR") || (record.countries.isEmpty && record.language == "tr") }
    var titleKey: String { "\(record.type.rawValue):\(record.tmdbId)" }
    var monthKey: Int { year * 100 + month }

    static func of(_ records: [AchievementRecord], calendar: Calendar) -> [WatchFact] {
        var iso = Calendar(identifier: .iso8601)
        iso.timeZone = calendar.timeZone
        return records.sorted { $0.watchedAt < $1.watchedAt }.map { r in
            let c = calendar.dateComponents([.year, .month, .day, .hour, .weekday], from: r.watchedAt)
            let day = calendar.startOfDay(for: r.watchedAt)
            let wc = iso.dateComponents([.yearForWeekOfYear, .weekOfYear], from: r.watchedAt)
            let utcDay = Calendar.dayNumber(year: c.year ?? 0, month: c.month ?? 1, day: c.day ?? 1)
            return WatchFact(
                record: r, date: day, hour: c.hour ?? 0, year: c.year ?? 0, month: c.month ?? 1, day: c.day ?? 1,
                weekday: ((c.weekday ?? 1) + 5) % 7 + 1,
                week: (wc.yearForWeekOfYear ?? 0) * 100 + (wc.weekOfYear ?? 0),
                dayNumber: utcDay
            )
        }
    }
}

extension Calendar {
    /// Gün sırası (1970'ten beri; saat dilimi ve yaz saatinden bağımsız).
    static func dayNumber(year: Int, month: Int, day: Int) -> Int {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        let date = utc.date(from: DateComponents(year: year, month: month, day: day)) ?? Date(timeIntervalSince1970: 0)
        return Int((date.timeIntervalSince1970 / 86_400).rounded(.down))
    }
}

enum FactMath {
    static func distinctMovies(_ f: [WatchFact], _ test: (WatchFact) -> Bool = { _ in true }) -> Int {
        Set(f.filter { $0.isMovie && test($0) }.map(\.record.tmdbId)).count
    }

    static func episodes(_ f: [WatchFact], _ test: (WatchFact) -> Bool = { _ in true }) -> Int {
        f.filter { !$0.isMovie && test($0) }.count
    }

    static func hours(_ f: [WatchFact], _ test: (WatchFact) -> Bool = { _ in true }) -> Int {
        f.filter(test).reduce(0) { $0 + $1.record.minutes } / 60
    }

    static func maxPerDay(_ f: [WatchFact], _ test: (WatchFact) -> Bool) -> Int {
        Dictionary(grouping: f.filter(test), by: \.dayNumber).values.map(\.count).max() ?? 0
    }

    static func daysWithAtLeast(_ f: [WatchFact], _ n: Int, _ test: (WatchFact) -> Bool) -> Int {
        Dictionary(grouping: f.filter(test), by: \.dayNumber).values.filter { $0.count >= n }.count
    }

    static func longestDailyStreak(_ f: [WatchFact]) -> Int { longestRun(Set(f.map(\.dayNumber))) }

    /// Pazartesi başlayan haftalar (Android ile aynı).
    static func longestWeeklyStreak(_ f: [WatchFact]) -> Int {
        // 1 Ocak 1970 Perşembe: pazartesiye hizalı hafta sırası.
        longestRun(Set(f.map { ($0.dayNumber - ($0.weekday - 1) + 3) / 7 }))
    }

    private static func longestRun(_ values: Set<Int>) -> Int {
        var best = 0
        var run = 0
        var previous: Int?
        for value in values.sorted() {
            run = previous.map { $0 + 1 == value } == true ? run + 1 : 1
            best = max(best, run)
            previous = value
        }
        return best
    }
}

enum BadgeScope: CaseIterable { case movie, series, both }
enum BadgeUnit { case count, hours, days, weeks }

struct BadgeContext {
    var completedSeries: Set<Int> = []
}

/// Rozet ailesi: aynı ölçünün kademeleri ("Sinefil I…VIII").
/// Ölçü kapanışları saf (yan etkisiz); hesap arka planda yapılır.
struct BadgeFamily: @unchecked Sendable {
    let key: String
    let scope: BadgeScope
    let tiers: [Int]
    var unit: BadgeUnit = .count
    /// false: ölçü zamana bağlı değil (kazanma tarihi bilinmez).
    var timed = true
    let metric: ([WatchFact], BadgeContext) -> Int
}

struct BadgeProgress {
    let family: BadgeFamily
    /// 1'den başlar.
    let tier: Int
    let target: Int
    let value: Int
    let earnedAt: Date?

    var earned: Bool { value >= target }
    var id: String { "\(family.key):\(tier)" }
    var fraction: Double { min(1, Double(value) / Double(target)) }
}

enum Badges {
    private static let horror = 27
    private static let romance = 10749

    private static func movieGenre(_ key: String, _ genre: Int, _ tiers: [Int] = [5, 25, 50]) -> BadgeFamily {
        BadgeFamily(key: key, scope: .movie, tiers: tiers) { f, _ in FactMath.distinctMovies(f) { $0.hasGenre(genre) } }
    }

    private static func seriesGenre(_ key: String, _ genre: Int, _ tiers: [Int] = [50, 250, 1000]) -> BadgeFamily {
        BadgeFamily(key: key, scope: .series, tiers: tiers) { f, _ in FactMath.episodes(f) { $0.hasGenre(genre) } }
    }

    private static func special(_ key: String, _ test: @escaping (WatchFact) -> Bool) -> BadgeFamily {
        BadgeFamily(key: key, scope: .both, tiers: [1]) { f, _ in f.contains(where: test) ? 1 : 0 }
    }

    static let all: [BadgeFamily] = [
        // Filmler
        BadgeFamily(key: "movies", scope: .movie, tiers: [1, 10, 25, 50, 100, 250, 500, 1000]) { f, _ in FactMath.distinctMovies(f) },
        BadgeFamily(key: "movie_hours", scope: .movie, tiers: [10, 50, 100, 250, 500, 1000], unit: .hours) { f, _ in FactMath.hours(f) { $0.isMovie } },
        BadgeFamily(key: "rewatch", scope: .movie, tiers: [1, 5, 20]) { f, _ in
            Dictionary(grouping: f.filter(\.isMovie), by: \.record.tmdbId).values.filter { $0.count >= 2 }.count
        },
        BadgeFamily(key: "decades", scope: .movie, tiers: [3, 5, 8, 10]) { f, _ in
            Set(f.filter(\.isMovie).compactMap { $0.record.year.map { $0 / 10 } }).count
        },
        BadgeFamily(key: "classics", scope: .movie, tiers: [1, 10, 25, 50]) { f, _ in FactMath.distinctMovies(f) { ($0.record.year ?? 9999) < 1970 } },
        BadgeFamily(key: "fresh", scope: .movie, tiers: [5, 20, 50]) { f, _ in FactMath.distinctMovies(f) { $0.record.year == $0.year } },
        BadgeFamily(key: "epic", scope: .movie, tiers: [1, 10, 25]) { f, _ in FactMath.distinctMovies(f) { ($0.record.runtime ?? 0) >= 150 } },
        BadgeFamily(key: "short", scope: .movie, tiers: [10, 50]) { f, _ in FactMath.distinctMovies(f) { (1...90).contains($0.record.runtime ?? 0) } },
        BadgeFamily(key: "double_feature", scope: .movie, tiers: [1, 5, 20]) { f, _ in FactMath.daysWithAtLeast(f, 2) { $0.isMovie } },
        BadgeFamily(key: "triple_feature", scope: .movie, tiers: [1, 5]) { f, _ in FactMath.daysWithAtLeast(f, 3) { $0.isMovie } },
        BadgeFamily(key: "yesilcam", scope: .movie, tiers: [5, 25, 100]) { f, _ in FactMath.distinctMovies(f) { $0.isTurkish } },
        BadgeFamily(key: "foreign", scope: .movie, tiers: [10, 50, 150]) { f, _ in
            FactMath.distinctMovies(f) { $0.record.language != nil && $0.record.language != "en" }
        },
        movieGenre("m_action", 28),
        movieGenre("m_adventure", 12),
        movieGenre("m_animation", 16),
        movieGenre("m_comedy", 35),
        movieGenre("m_crime", 80),
        movieGenre("m_documentary", 99, [3, 15, 40]),
        movieGenre("m_drama", 18, [10, 50, 100]),
        movieGenre("m_family", 10751),
        movieGenre("m_fantasy", 14),
        movieGenre("m_history", 36, [3, 15, 30]),
        movieGenre("m_horror", horror),
        movieGenre("m_music", 10402, [3, 10, 25]),
        movieGenre("m_mystery", 9648),
        movieGenre("m_romance", romance),
        movieGenre("m_scifi", 878),
        movieGenre("m_thriller", 53),
        movieGenre("m_war", 10752, [3, 10, 25]),
        movieGenre("m_western", 37, [3, 10, 25]),

        // Diziler
        BadgeFamily(key: "episodes", scope: .series, tiers: [1, 50, 100, 250, 500, 1000, 2500, 5000]) { f, _ in FactMath.episodes(f) },
        BadgeFamily(key: "series_hours", scope: .series, tiers: [10, 50, 100, 250, 500, 1000], unit: .hours) { f, _ in FactMath.hours(f) { !$0.isMovie } },
        BadgeFamily(key: "series_started", scope: .series, tiers: [5, 20, 50, 100]) { f, _ in
            Set(f.filter { !$0.isMovie }.map(\.record.tmdbId)).count
        },
        BadgeFamily(key: "series_completed", scope: .series, tiers: [1, 5, 10, 25, 50, 100], timed: false) { _, c in c.completedSeries.count },
        BadgeFamily(key: "binge", scope: .series, tiers: [5, 8, 12, 20]) { f, _ in FactMath.maxPerDay(f) { !$0.isMovie } },
        BadgeFamily(key: "devoted", scope: .series, tiers: [50, 100, 250]) { f, _ in
            Dictionary(grouping: f.filter { !$0.isMovie }, by: \.record.tmdbId).values.map(\.count).max() ?? 0
        },
        BadgeFamily(key: "pilots", scope: .series, tiers: [5, 25, 75]) { f, _ in
            Set(f.filter { !$0.isMovie && $0.record.season == 1 && $0.record.episode == 1 }.map(\.record.tmdbId)).count
        },
        BadgeFamily(key: "yerli_dizi", scope: .series, tiers: [50, 250, 1000]) { f, _ in FactMath.episodes(f) { $0.isTurkish } },
        BadgeFamily(key: "kdrama", scope: .series, tiers: [20, 100, 300]) { f, _ in FactMath.episodes(f) { $0.fromCountry("KR") } },
        BadgeFamily(key: "anime", scope: .series, tiers: [20, 100, 500]) { f, _ in
            FactMath.episodes(f) { $0.hasGenre(16) && ($0.fromCountry("JP") || $0.record.language == "ja") }
        },
        seriesGenre("s_action", 10759),
        seriesGenre("s_comedy", 35),
        seriesGenre("s_crime", 80),
        seriesGenre("s_documentary", 99, [10, 50, 150]),
        seriesGenre("s_drama", 18, [100, 500, 2000]),
        seriesGenre("s_mystery", 9648),
        seriesGenre("s_reality", 10764, [20, 100, 300]),
        seriesGenre("s_scifi", 10765),
        seriesGenre("s_war", 10768, [20, 100, 300]),

        // Ortak
        BadgeFamily(key: "total_hours", scope: .both, tiers: [24, 100, 250, 500, 1000, 2500], unit: .hours) { f, _ in FactMath.hours(f) },
        BadgeFamily(key: "titles", scope: .both, tiers: [10, 100, 250, 500]) { f, _ in Set(f.map(\.titleKey)).count },
        BadgeFamily(key: "countries", scope: .both, tiers: [5, 10, 25, 50]) { f, _ in Set(f.flatMap(\.record.countries)).count },
        BadgeFamily(key: "languages", scope: .both, tiers: [3, 5, 10, 20]) { f, _ in Set(f.compactMap(\.record.language)).count },
        BadgeFamily(key: "genres", scope: .both, tiers: [5, 10, 15]) { f, _ in Set(f.flatMap(\.record.genreIds)).count },
        BadgeFamily(key: "night_owl", scope: .both, tiers: [10, 50, 200]) { f, _ in f.filter { (0...4).contains($0.hour) }.count },
        BadgeFamily(key: "early_bird", scope: .both, tiers: [5, 25, 100]) { f, _ in f.filter { (5...8).contains($0.hour) }.count },
        BadgeFamily(key: "weekend", scope: .both, tiers: [50, 200, 500]) { f, _ in f.filter(\.isWeekend).count },
        BadgeFamily(key: "streak", scope: .both, tiers: [3, 7, 14, 30, 60], unit: .days) { f, _ in FactMath.longestDailyStreak(f) },
        BadgeFamily(key: "weekly_streak", scope: .both, tiers: [4, 12, 26, 52], unit: .weeks) { f, _ in FactMath.longestWeeklyStreak(f) },
        BadgeFamily(key: "active_days", scope: .both, tiers: [30, 100, 365, 1000], unit: .days) { f, _ in Set(f.map(\.dayNumber)).count },
        special("new_year") { ($0.month == 12 && $0.day == 31 && $0.hour >= 20) || ($0.month == 1 && $0.day == 1 && $0.hour < 6) },
        special("friday13") { $0.day == 13 && $0.weekday == 5 && $0.hasGenre(horror) },
        special("halloween") { $0.month == 10 && $0.day == 31 && $0.hasGenre(horror) },
        special("valentine") { $0.month == 2 && $0.day == 14 && $0.hasGenre(romance) },
        special("republic") { $0.month == 10 && $0.day == 29 && $0.isTurkish },
        special("custom") { $0.record.tmdbId < 0 },
    ]

    /// Her kademenin ilerlemesi; kazanma tarihi hedefin ilk aşıldığı an (ikili arama; ölçüler önekte azalmaz).
    static func evaluate(_ facts: [WatchFact], context: BadgeContext = BadgeContext()) -> [BadgeProgress] {
        all.flatMap { family -> [BadgeProgress] in
            let value = family.metric(facts, context)
            return family.tiers.enumerated().map { index, target in
                let earnedAt = value >= target && family.timed ? firstReach(facts, context, family, target) : nil
                return BadgeProgress(family: family, tier: index + 1, target: target, value: value, earnedAt: earnedAt)
            }
        }
    }

    private static func firstReach(_ facts: [WatchFact], _ context: BadgeContext, _ family: BadgeFamily, _ target: Int) -> Date? {
        guard !facts.isEmpty else { return nil }
        var low = 1
        var high = facts.count
        while low < high {
            let mid = (low + high) / 2
            if family.metric(Array(facts[0..<mid]), context) >= target { high = mid } else { low = mid + 1 }
        }
        return facts[low - 1].record.watchedAt
    }

    static func roman(_ n: Int) -> String {
        let list = ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]
        return list.indices.contains(n - 1) ? list[n - 1] : "\(n)"
    }
}

/// Bingo karesi ya da haftalık görev koşulu; `count(dönem, öncesi)`.
struct Challenge: @unchecked Sendable {
    let key: String
    var target = 1
    let count: ([WatchFact], [WatchFact]) -> Int
}

struct ChallengeState {
    let challenge: Challenge
    let value: Int

    var done: Bool { value >= challenge.target }
    var shown: Int { min(value, challenge.target) }
}

private func anyChallenge(_ key: String, _ test: @escaping (WatchFact) -> Bool) -> Challenge {
    Challenge(key: key) { p, _ in p.contains(where: test) ? 1 : 0 }
}

private func movieChallenge(_ key: String, _ test: @escaping (WatchFact) -> Bool) -> Challenge {
    anyChallenge(key) { $0.isMovie && test($0) }
}

private func genreChallenge(_ key: String, _ ids: Int...) -> Challenge {
    anyChallenge(key) { f in f.record.genreIds.contains { ids.contains($0) } }
}

/// Aylık bingo: 5×5, ortası serbest; kart aya göre tohumla hep aynı (Android ile aynı kart).
enum Bingo {
    static let size = 5
    static let freeIndex = 12

    static let pool: [Challenge] = [
        anyChallenge("tr_title") { $0.isTurkish },
        anyChallenge("kr_title") { $0.fromCountry("KR") },
        anyChallenge("jp_title") { $0.fromCountry("JP") },
        anyChallenge("fr_title") { $0.fromCountry("FR") },
        anyChallenge("es_title") { $0.record.language == "es" },
        anyChallenge("in_title") { $0.fromCountry("IN") },
        movieChallenge("non_english_movie") { $0.record.language != nil && $0.record.language != "en" },
        movieChallenge("pre1970_movie") { ($0.record.year ?? 9999) < 1970 },
        movieChallenge("y80s_movie") { (1980...1989).contains($0.record.year ?? 0) },
        movieChallenge("y90s_movie") { (1990...1999).contains($0.record.year ?? 0) },
        movieChallenge("this_year_movie") { $0.record.year == $0.year },
        movieChallenge("short_movie") { (1...90).contains($0.record.runtime ?? 0) },
        movieChallenge("long_movie") { ($0.record.runtime ?? 0) >= 150 },
        genreChallenge("documentary", 99),
        genreChallenge("animation", 16),
        movieChallenge("horror_movie") { $0.hasGenre(27) },
        movieChallenge("romance_movie") { $0.hasGenre(10749) },
        genreChallenge("scifi", 878, 10765),
        movieChallenge("western_movie") { $0.hasGenre(37) },
        genreChallenge("music", 10402),
        genreChallenge("war", 10752, 10768),
        genreChallenge("crime", 80),
        genreChallenge("comedy", 35),
        genreChallenge("thriller", 53),
        genreChallenge("family", 10751, 10762),
        genreChallenge("fantasy", 14, 10765),
        genreChallenge("mystery", 9648),
        genreChallenge("history", 36),
        genreChallenge("adventure", 12, 10759),
        genreChallenge("drama", 18),
        Challenge(key: "two_movies_day") { p, _ in FactMath.maxPerDay(p) { $0.isMovie } >= 2 ? 1 : 0 },
        Challenge(key: "five_episodes_day") { p, _ in FactMath.maxPerDay(p) { !$0.isMovie } >= 5 ? 1 : 0 },
        anyChallenge("pilot") { !$0.isMovie && $0.record.season == 1 && $0.record.episode == 1 },
        anyChallenge("after_midnight") { (0...4).contains($0.hour) },
        anyChallenge("before_nine") { (5...8).contains($0.hour) },
        anyChallenge("monday") { $0.weekday == 1 },
        Challenge(key: "weekend_three_hours") { p, _ in
            Dictionary(grouping: p.filter(\.isWeekend), by: \.dayNumber).values.contains { day in day.reduce(0) { $0 + $1.record.minutes } >= 180 } ? 1 : 0
        },
        Challenge(key: "new_country") { p, b in
            let seen = Set(b.flatMap(\.record.countries))
            return p.contains { f in f.record.countries.contains { !seen.contains($0) } } ? 1 : 0
        },
        Challenge(key: "new_language") { p, b in
            let seen = Set(b.compactMap(\.record.language))
            return p.contains { f in f.record.language.map { !seen.contains($0) } ?? false } ? 1 : 0
        },
        Challenge(key: "rewatch") { p, b in
            let before = Set(b.filter(\.isMovie).map(\.record.tmdbId))
            let inPeriod = Dictionary(grouping: p.filter(\.isMovie), by: \.record.tmdbId).mapValues(\.count)
            return inPeriod.contains { id, n in before.contains(id) || n >= 2 } ? 1 : 0
        },
        Challenge(key: "ten_days", target: 10) { p, _ in Set(p.map(\.dayNumber)).count },
        anyChallenge("tr_series") { !$0.isMovie && $0.isTurkish },
        anyChallenge("anime_episode") { !$0.isMovie && $0.hasGenre(16) && ($0.fromCountry("JP") || $0.record.language == "ja") },
    ]

    struct Card {
        let year: Int
        let month: Int
        let squares: [ChallengeState?]

        func marked(_ index: Int) -> Bool { index == Bingo.freeIndex || squares[index]?.done == true }
        var markedCount: Int { squares.indices.filter(marked).count }
        var lines: Int { Bingo.lines.filter { $0.allSatisfy(marked) }.count }
        var full: Bool { markedCount == Bingo.size * Bingo.size }
    }

    static let lines: [[Int]] = {
        var out: [[Int]] = []
        for r in 0..<size { out.append((0..<size).map { r * size + $0 }) }
        for c in 0..<size { out.append((0..<size).map { $0 * size + c }) }
        out.append((0..<size).map { $0 * size + $0 })
        out.append((0..<size).map { $0 * size + (size - 1 - $0) })
        return out
    }()

    /// Ayın 24 karesinin anahtarları (ortası nil).
    static func challenges(year: Int, month: Int) -> [Challenge?] {
        let picked = Array(KotlinRandom.shuffled(pool, seed: Int32(year * 100 + month)).prefix(size * size - 1))
        return picked.prefix(freeIndex).map { Optional($0) } + [nil] + picked.dropFirst(freeIndex).map { Optional($0) }
    }

    static func card(year: Int, month: Int, facts: [WatchFact]) -> Card {
        let key = year * 100 + month
        let period = facts.filter { $0.monthKey == key }
        let before = facts.filter { $0.monthKey < key }
        return Card(year: year, month: month, squares: challenges(year: year, month: month).map { c in
            c.map { ChallengeState(challenge: $0, value: $0.count(period, before)) }
        })
    }
}

/// Haftalık görevler: her hafta (pazartesi başlar) üç görev; ikisi biten hafta tamam, art arda tamam haftalar seri.
enum WeeklyQuests {
    static let perWeek = 3
    static let needed = 2

    static let pool: [Challenge] = [
        Challenge(key: "q_hours_5", target: 5) { p, _ in FactMath.hours(p) },
        Challenge(key: "q_hours_10", target: 10) { p, _ in FactMath.hours(p) },
        Challenge(key: "q_movies_2", target: 2) { p, _ in FactMath.distinctMovies(p) },
        Challenge(key: "q_movies_3", target: 3) { p, _ in FactMath.distinctMovies(p) },
        Challenge(key: "q_episodes_6", target: 6) { p, _ in FactMath.episodes(p) },
        Challenge(key: "q_episodes_10", target: 10) { p, _ in FactMath.episodes(p) },
        Challenge(key: "q_countries_3", target: 3) { p, _ in Set(p.flatMap(\.record.countries)).count },
        Challenge(key: "q_genres_3", target: 3) { p, _ in Set(p.filter(\.isMovie).flatMap(\.record.genreIds)).count },
        Challenge(key: "q_new_series") { p, _ in p.contains { !$0.isMovie && $0.record.season == 1 && $0.record.episode == 1 } ? 1 : 0 },
        Challenge(key: "q_days_4", target: 4) { p, _ in Set(p.map(\.dayNumber)).count },
        Challenge(key: "q_non_english", target: 2) { p, _ in
            Set(p.filter { $0.record.language != nil && $0.record.language != "en" }.map(\.titleKey)).count
        },
        Challenge(key: "q_old_movie") { p, _ in p.contains { $0.isMovie && ($0.record.year ?? 9999) < 1990 } ? 1 : 0 },
        Challenge(key: "q_documentary") { p, _ in p.contains { $0.hasGenre(99) } ? 1 : 0 },
        Challenge(key: "q_weekend_movie") { p, _ in p.contains { $0.isMovie && $0.isWeekend } ? 1 : 0 },
        Challenge(key: "q_turkish", target: 2) { p, _ in p.filter(\.isTurkish).count },
        Challenge(key: "q_mix") { p, _ in p.contains(where: \.isMovie) && p.filter { !$0.isMovie }.count >= 3 ? 1 : 0 },
    ]

    static func weekId(_ date: Date, calendar: Calendar) -> Int {
        var iso = Calendar(identifier: .iso8601)
        iso.timeZone = calendar.timeZone
        let c = iso.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return (c.yearForWeekOfYear ?? 0) * 100 + (c.weekOfYear ?? 0)
    }

    static func challenges(_ weekId: Int) -> [Challenge] {
        Array(KotlinRandom.shuffled(pool, seed: Int32(truncatingIfNeeded: weekId * 31 + 7)).prefix(perWeek))
    }

    static func week(_ weekId: Int, facts: [WatchFact]) -> [ChallengeState] {
        let period = facts.filter { $0.week == weekId }
        let before = facts.filter { $0.week < weekId }
        return challenges(weekId).map { ChallengeState(challenge: $0, value: $0.count(period, before)) }
    }

    static func completed(_ states: [ChallengeState]) -> Bool { states.filter(\.done).count >= needed }

    /// Güncel seri: bu hafta tamamsa bu haftadan, değilse geçen haftadan geriye art arda tamam haftalar.
    static func streak(_ facts: [WatchFact], today: Date, calendar: Calendar) -> Int {
        guard let first = facts.first?.date else { return 0 }
        var monday = CalendarMath.weekStart(today, calendar: calendar)
        if !completed(week(weekId(monday, calendar: calendar), facts: facts)) {
            monday = calendar.date(byAdding: .day, value: -7, to: monday) ?? monday
        }
        var count = 0
        while let sunday = calendar.date(byAdding: .day, value: 6, to: monday), sunday >= first,
              completed(week(weekId(monday, calendar: calendar), facts: facts)) {
            count += 1
            monday = calendar.date(byAdding: .day, value: -7, to: monday) ?? monday
        }
        return count
    }
}

/// Eleme turnuvası (Android `Tournament`): her eşleşmede biri seçilir; tek kalan akşamın seçimi. Kaydedilmez.
struct Tournament<T: Equatable> {
    var pending: [T]
    var advanced: [T] = []
    var round = 1

    var winner: T? { pending.isEmpty && advanced.count == 1 ? advanced.first : nil }
    var match: (T, T)? { pending.count >= 2 ? (pending[0], pending[1]) : nil }
    var isFinal: Bool { pending.count == 2 && advanced.isEmpty }

    func choose(_ choice: T) -> Tournament {
        guard let m = match, choice == m.0 || choice == m.1 else { return self }
        return Tournament(pending: Array(pending.dropFirst(2)), advanced: advanced + [choice], round: round).settle()
    }

    private func settle() -> Tournament {
        if pending.count >= 2 { return self }
        if pending.count == 1 { return Tournament(pending: advanced + pending, advanced: [], round: round + 1) }
        if advanced.count > 1 { return Tournament(pending: advanced, advanced: [], round: round + 1) }
        return self
    }

    static func start(_ entrants: [T]) -> Tournament {
        entrants.count == 1 ? Tournament(pending: [], advanced: entrants) : Tournament(pending: entrants)
    }
}
