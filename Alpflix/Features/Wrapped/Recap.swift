import Foundation

/// Wrapped dönemi (3.0, Alptrack'teki mantık; Android 8.0 ile aynı): ay, yıl ya da tüm zamanlar.
struct RecapPeriod: Hashable, Identifiable {
    var year: Int?
    var month: Int?

    var id: String { "\(year ?? 0)-\(month ?? 0)" }
    var isAllTime: Bool { year == nil }
    var isMonth: Bool { year != nil && month != nil }

    func contains(_ date: Date, calendar: Calendar) -> Bool {
        guard let year else { return true }
        let c = calendar.dateComponents([.year, .month], from: date)
        if c.year != year { return false }
        return month == nil || c.month == month
    }
}

/// Özetin girdisi: tek izleme (tekrar izlemeler ayrı kayıt).
struct RecapEvent: Hashable {
    let type: MediaType
    let tmdbId: Int
    let season: Int?
    let episode: Int?
    let at: Date

    var key: String { "\(type.rawValue):\(tmdbId)" }
}

struct RecapTitle: Hashable, Identifiable {
    let ref: MediaRef
    /// Dizide bölüm, filmde izleme sayısı.
    var count: Int
    var minutes: Int

    var id: String { ref.id }
}

struct RecapPerson: Hashable, Identifiable {
    let id: Int
    let name: String
    let profilePath: String?
    var titles: Int
    var watches: Int
    var roles: [String]
}

/// Yapımın kişileri: ilk 8 oyuncu ve yapımcılar (dizide yaratıcılar, filmde yönetmenler).
struct TitlePeople: Hashable {
    struct Person: Hashable {
        let id: Int
        let name: String
        let profilePath: String?
    }

    let cast: [Person]
    let makers: [Person]
}

struct Marathon: Hashable {
    let day: Date
    let episodes: Int
    let title: String
    let posterPath: String?
}

struct Recap {
    var period: RecapPeriod
    var episodes = 0
    var movies = 0
    var minutes = 0
    var shows = 0
    var activeDays = 0
    var newShows = 0
    var longestStreak = 0
    var topShows: [RecapTitle] = []
    var movieList: [RecapTitle] = []
    var marathon: Marathon?
    /// 1 = Pazartesi … 7 = Pazar.
    var busiestWeekday: Int?
    /// Pazartesi..Pazar.
    var weekdayCounts = [Int](repeating: 0, count: 7)
    /// Tür adı → dakika, çoktan aza.
    var topGenres: [(name: String, minutes: Int)] = []
    var actors: [RecapPerson] = []
    var creators: [RecapPerson] = []
    var posters: [String] = []
    var first: Date?
    var last: Date?

    var isEmpty: Bool { episodes == 0 && movies == 0 }

    /// Kişi bilgisi gereken yapımlar, çoktan aza.
    var titleRefs: [MediaRef] { (topShows + movieList).sorted { $0.count > $1.count }.map(\.ref) }
}

enum Recaps {
    static let actors = 12
    static let creators = 8
    static let castPerTitle = 8

    /// `minutes`: yapımın süresi (dizide bölüm), bilinmiyorsa film 105, bölüm 42 (İstatistikler ile aynı).
    static func build(
        events all: [RecapEvent],
        period: RecapPeriod,
        calendar: Calendar,
        title: (String) -> MediaRef?,
        facts: (String) -> TitleFacts?,
        people: [String: TitlePeople] = [:]
    ) -> Recap {
        var r = Recap(period: period)
        let events = all.filter { period.contains($0.at, calendar: calendar) }.sorted { $0.at < $1.at }
        var titles: [String: RecapTitle] = [:]
        var order: [String] = []
        var dayCounts: [Date: Int] = [:]
        var dayEpisodes: [Date: [Int: Int]] = [:]
        var genreMinutes: [String: Int] = [:]
        var genreOrder: [String] = []
        for e in events {
            let f = facts(e.key)
            let minutes = f?.minutes ?? (e.type == .movie ? 105 : 42)
            if titles[e.key] == nil {
                let ref = title(e.key) ?? MediaRef(tmdbId: e.tmdbId, type: e.type, title: "…")
                titles[e.key] = RecapTitle(ref: ref, count: 0, minutes: 0)
                order.append(e.key)
            }
            titles[e.key]!.count += 1
            titles[e.key]!.minutes += minutes
            r.minutes += minutes
            if e.type == .movie { r.movies += 1 } else { r.episodes += 1 }
            let day = calendar.startOfDay(for: e.at)
            dayCounts[day, default: 0] += 1
            let weekday = (calendar.component(.weekday, from: e.at) + 5) % 7 // Pazartesi = 0
            r.weekdayCounts[weekday] += 1
            if e.type == .tv { dayEpisodes[day, default: [:]][e.tmdbId, default: 0] += 1 }
            for g in f?.genres ?? [] {
                if genreMinutes[g] == nil { genreOrder.append(g) }
                genreMinutes[g, default: 0] += minutes
            }
        }
        let list = order.compactMap { titles[$0] }
        let byCount: (RecapTitle, RecapTitle) -> Bool = { $0.count != $1.count ? $0.count > $1.count : $0.minutes > $1.minutes }
        r.topShows = stable(list.filter { $0.ref.type == .tv }, by: byCount)
        r.movieList = stable(list.filter { $0.ref.type == .movie }, by: byCount)
        r.shows = r.topShows.count

        for (day, perShow) in dayEpisodes.sorted(by: { $0.key < $1.key }) {
            let total = perShow.values.reduce(0, +)
            if total > (r.marathon?.episodes ?? 0) {
                let topId = perShow.max { $0.value != $1.value ? $0.value < $1.value : $0.key > $1.key }!.key
                let t = titles["tv:\(topId)"]!
                r.marathon = Marathon(day: day, episodes: total, title: t.ref.title, posterPath: t.ref.posterPath)
            }
        }

        let days = dayCounts.keys.sorted()
        var run = 0
        var prev: Date?
        for d in days {
            if let p = prev, calendar.date(byAdding: .day, value: 1, to: p) == d { run += 1 } else { run = 1 }
            r.longestStreak = max(r.longestStreak, run)
            prev = d
        }
        r.activeDays = days.count
        if let maxCount = r.weekdayCounts.max(), maxCount > 0, let i = r.weekdayCounts.firstIndex(of: maxCount) {
            r.busiestWeekday = i + 1
        }

        var firstWatch: [Int: Date] = [:]
        for e in all where e.type == .tv {
            if let cur = firstWatch[e.tmdbId], cur <= e.at { continue }
            firstWatch[e.tmdbId] = e.at
        }
        r.newShows = r.topShows.filter { firstWatch[$0.ref.tmdbId].map { period.contains($0, calendar: calendar) } ?? false }.count

        var actorMap: [Int: RecapPerson] = [:]
        var actorOrder: [Int] = []
        var creatorMap: [Int: RecapPerson] = [:]
        var creatorOrder: [Int] = []
        func add(_ p: TitlePeople.Person, _ t: RecapTitle, _ map: inout [Int: RecapPerson], _ order: inout [Int]) {
            if map[p.id] == nil {
                map[p.id] = RecapPerson(id: p.id, name: p.name, profilePath: p.profilePath, titles: 0, watches: 0, roles: [])
                order.append(p.id)
            }
            map[p.id]!.titles += 1
            map[p.id]!.watches += t.count
            map[p.id]!.roles.append(t.ref.title)
        }
        for t in list {
            guard let ppl = people[t.ref.id] else { continue }
            var seen = Set<Int>()
            for p in ppl.cast.prefix(castPerTitle) where seen.insert(p.id).inserted { add(p, t, &actorMap, &actorOrder) }
            var seenMakers = Set<Int>()
            for p in ppl.makers where seenMakers.insert(p.id).inserted { add(p, t, &creatorMap, &creatorOrder) }
        }
        let rank: (RecapPerson, RecapPerson) -> Bool = { $0.titles != $1.titles ? $0.titles > $1.titles : $0.watches > $1.watches }
        r.actors = Array(stable(actorOrder.compactMap { actorMap[$0] }, by: rank).prefix(actors))
        r.creators = Array(stable(creatorOrder.compactMap { creatorMap[$0] }, by: rank).prefix(creators))
        r.topGenres = stable(genreOrder.map { (name: $0, minutes: genreMinutes[$0] ?? 0) }) { $0.minutes > $1.minutes }
        r.posters = (r.topShows + r.movieList).compactMap(\.ref.posterPath)
        r.first = events.first.map { calendar.startOfDay(for: $0.at) }
        r.last = events.last.map { calendar.startOfDay(for: $0.at) }
        return r
    }

    /// Kararlı sıralama: eşitlikte ilk görülen önce (Android ile aynı sonuç).
    static func stable<T>(_ items: [T], by less: (T, T) -> Bool) -> [T] {
        items.enumerated().sorted { a, b in
            if less(a.element, b.element) { return true }
            if less(b.element, a.element) { return false }
            return a.offset < b.offset
        }
        .map(\.element)
    }

    /// Süreyi anlatan karşılaştırma (Alptrack'teki gibi).
    enum Comparison: Equatable {
        /// Aralıksız gün, onda bir hassasiyetle (×10).
        case days(Int)
        case flights(Int)
        case trains(Int)
        case halves(Int)
        case start
    }

    static func comparison(minutes: Int) -> Comparison {
        let h = Double(minutes) / 60
        if h >= 48 { return .days(Int((h / 24 * 10).rounded())) }
        if h >= 10 { return .flights(max(1, Int(h / 10.5))) }
        if h >= 4 { return .trains(max(1, Int(h / 4.5))) }
        if h >= 1 { return .halves(Int((h * 2).rounded())) }
        return .start
    }
}
