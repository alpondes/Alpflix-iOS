import Foundation

// Sinema galaksisi, sinema kartları ve haftalık gazete (Aşama 7.14; Android `domain/galaxy`, `domain/cards`, `domain/gazette`
// ve `domain/facts` ile aynı kurallar). Puan yok: kart nadirliği TMDB oy sayısından (tanınırlık).

struct FactPerson: Codable, Hashable {
    let id: Int
    let name: String
    var director = false
}

/// TMDB'nin bu yapım için önerdiği yapım (izlenmemişse galakside sisli yıldız).
struct FactRec: Codable, Hashable {
    let id: Int
    let mediaType: String
    let title: String
    var year: Int?
    var poster: String?
    var genres: [Int] = []

    var key: String { "\(mediaType):\(id)" }
    var ref: MediaRef { MediaRef(tmdbId: id, type: mediaType == "tv" ? .tv : .movie, title: title, posterPath: poster, year: year) }
}

/// İzlenen yapımın kalıcı özeti (cihazda dosyada; yapım başına tek TMDB isteği).
struct TitleProfile: Codable, Hashable {
    let key: String
    let title: String
    var year: Int?
    var poster: String?
    var genres: [Int] = []
    var countries: [String] = []
    /// Tanınırlık (kart nadirliği); ortalama puan değil, tutulmaz.
    var voteCount = 0
    var people: [FactPerson] = []
    var recommendations: [FactRec] = []
}

/// İzlenmiş yapım (geçmişten derlenir).
struct WatchedTitle: Hashable {
    let key: String
    let id: Int
    let mediaType: String
    let title: String
    let year: Int?
    let poster: String?
    let genres: [Int]
    let countries: [String]
    let minutes: Int
    let firstWatchedAt: Date
    let lastWatchedAt: Date
    /// Film en az iki kez ya da bir bölüm tekrar izlendi.
    let rewatched: Bool
}

enum WatchedTitles {
    /// İzleme kayıtlarından yapım başına özet (ilk izlemeye göre).
    static func of(_ records: [AchievementRecord], titles: [String: MediaRef]) -> [WatchedTitle] {
        var order: [String] = []
        var groups: [String: [AchievementRecord]] = [:]
        for r in records.sorted(by: { $0.watchedAt < $1.watchedAt }) where r.tmdbId != 0 {
            let key = "\(r.type.rawValue):\(r.tmdbId)"
            if groups[key] == nil { order.append(key) }
            groups[key, default: []].append(r)
        }
        return order.compactMap { key -> WatchedTitle? in
            guard let list = groups[key], let first = list.first else { return nil }
            let rewatched = first.isMovie ? list.count >= 2
                : Dictionary(grouping: list) { "\($0.season ?? 0):\($0.episode ?? 0)" }.values.contains { $0.count >= 2 }
            let ref = titles[key]
            return WatchedTitle(
                key: key, id: first.tmdbId, mediaType: first.type.rawValue, title: ref?.title ?? "", year: ref?.year ?? first.year,
                poster: ref?.posterPath, genres: first.genreIds, countries: first.countries,
                minutes: list.reduce(0) { $0 + $1.minutes },
                firstWatchedAt: list.map(\.watchedAt).min()!, lastWatchedAt: list.map(\.watchedAt).max()!, rewatched: rewatched
            )
        }
    }
}

// MARK: Galaksi

struct Star: Hashable {
    let key: String
    let id: Int
    let mediaType: String
    let title: String
    let year: Int?
    let poster: String?
    let x: Double
    let y: Double
    let radius: Double
    let genre: Int?
    /// İzlenmemiş: sisin içinde.
    let fog: Bool
    var links = 0

    var ref: MediaRef { MediaRef(tmdbId: id, type: mediaType == "tv" ? .tv : .movie, title: title, posterPath: poster, year: year) }
}

struct Constellation: Hashable {
    let personId: Int
    let name: String
    let director: Bool
    let stars: [Int]
}

struct Cluster: Hashable {
    let genre: Int?
    let x: Double
    let y: Double
    let radius: Double
    let count: Int
}

struct GalaxyMap {
    let stars: [Star]
    let constellations: [Constellation]
    let clusters: [Cluster]
    let extent: Double

    var watchedCount: Int { stars.filter { !$0.fog }.count }
    var fogCount: Int { stars.filter(\.fog).count }
    var explored: Double { stars.isEmpty ? 0 : Double(watchedCount) / Double(stars.count) }
}

enum Galaxy {
    static let starSpacing = 16.0
    private static let clusterGap = 48.0
    private static let goldenAngle = 2.3999632
    static let maxFog = 160
    static let maxConstellations = 60

    static func build(_ watched: [WatchedTitle], _ profiles: [String: TitleProfile]) -> GalaxyMap {
        let watchedKeys = Set(watched.map(\.key))
        let fog = fogCandidates(watched, profiles, watchedKeys: watchedKeys)
        var groupOrder: [Int?] = []
        var groups: [Int?: [(w: WatchedTitle?, f: (rec: FactRec, links: Int)?)]] = [:]
        func add(_ genre: Int?, _ member: (w: WatchedTitle?, f: (rec: FactRec, links: Int)?)) {
            if groups[genre] == nil { groupOrder.append(genre) }
            groups[genre, default: []].append(member)
        }
        for w in watched { add(w.genres.first ?? profiles[w.key]?.genres.first, (w, nil)) }
        for f in fog { add(f.rec.genres.first, (nil, f)) }
        let ordered = Recaps.stable(groupOrder) { (groups[$0]?.count ?? 0) > (groups[$1]?.count ?? 0) }
        var placed: [Cluster] = []
        var stars: [Star] = []
        for (index, genre) in ordered.enumerated() {
            let members = groups[genre] ?? []
            let radius = starSpacing * (Double(members.count) + 1).squareRoot() + starSpacing
            let (cx, cy) = place(index, radius, placed)
            placed.append(Cluster(genre: genre, x: cx, y: cy, radius: radius, count: members.count))
            let sorted = Recaps.stable(members) { a, b in
                let fa = a.w == nil, fb = b.w == nil
                if fa != fb { return !fa }
                return (a.w?.firstWatchedAt ?? .distantFuture) < (b.w?.firstWatchedAt ?? .distantFuture)
            }
            for (j, member) in sorted.enumerated() {
                let r = starSpacing * (Double(j) + 0.5).squareRoot()
                let a = Double(j) * goldenAngle + Double(index)
                let x = cx + r * cos(a)
                let y = cy + r * sin(a)
                if let w = member.w {
                    stars.append(Star(key: w.key, id: w.id, mediaType: w.mediaType, title: w.title, year: w.year, poster: w.poster,
                                      x: x, y: y, radius: starRadius(w.minutes), genre: genre, fog: false))
                } else if let f = member.f {
                    stars.append(Star(key: f.rec.key, id: f.rec.id, mediaType: f.rec.mediaType, title: f.rec.title, year: f.rec.year,
                                      poster: f.rec.poster, x: x, y: y, radius: 2.5, genre: genre, fog: true, links: f.links))
                }
            }
        }
        let extent = placed.map { ($0.x * $0.x + $0.y * $0.y).squareRoot() + $0.radius }.max() ?? starSpacing
        return GalaxyMap(stars: stars, constellations: constellations(stars, watched, profiles), clusters: placed, extent: extent)
    }

    /// Yıldız büyüklüğü izleme süresiyle (logaritmik).
    static func starRadius(_ minutes: Int) -> Double { 3 + 1.4 * log(1 + Double(minutes) / 60) }

    /// İzlediklerinin en çok önerdiği izlenmemiş yapımlar.
    static func fogCandidates(_ watched: [WatchedTitle], _ profiles: [String: TitleProfile], watchedKeys: Set<String>) -> [(rec: FactRec, links: Int)] {
        var order: [String] = []
        var first: [String: FactRec] = [:]
        var counts: [String: Int] = [:]
        for w in watched {
            for rec in profiles[w.key]?.recommendations ?? [] where !watchedKeys.contains(rec.key) {
                if first[rec.key] == nil { first[rec.key] = rec; order.append(rec.key) }
                counts[rec.key, default: 0] += 1
            }
        }
        return order.map { (rec: first[$0]!, links: counts[$0]!) }
            .sorted { $0.links != $1.links ? $0.links > $1.links : $0.rec.key < $1.rec.key }
            .prefix(maxFog).map { $0 }
    }

    private static func place(_ index: Int, _ radius: Double, _ placed: [Cluster]) -> (Double, Double) {
        guard !placed.isEmpty else { return (0, 0) }
        var step = 0
        while true {
            let r = 20.0 * Double(step)
            let a = Double(step) * goldenAngle
            let x = r * cos(a)
            let y = r * sin(a)
            if placed.allSatisfy({ c in ((c.x - x) * (c.x - x) + (c.y - y) * (c.y - y)).squareRoot() >= c.radius + radius + clusterGap }) {
                return (x, y)
            }
            step += 1
        }
    }

    /// Takımyıldızlar: en az iki izlenmiş yapımda yönetmen ya da üç yapımda oyuncu olan kişiler, yıla göre birleşir.
    static func constellations(_ stars: [Star], _ watched: [WatchedTitle], _ profiles: [String: TitleProfile]) -> [Constellation] {
        var index: [String: Int] = [:]
        for (i, s) in stars.enumerated() where !s.fog { index[s.key] = i }
        var byPerson: [Int: [String]] = [:]
        var names: [Int: (name: String, director: Bool)] = [:]
        for w in watched {
            var seen = Set<Int>()
            for p in profiles[w.key]?.people ?? [] where seen.insert(p.id).inserted {
                byPerson[p.id, default: []].append(w.key)
                if let known = names[p.id] {
                    if p.director && !known.director { names[p.id] = (p.name, p.director) }
                } else {
                    names[p.id] = (p.name, p.director)
                }
            }
        }
        let list = byPerson.compactMap { id, keys -> Constellation? in
            guard let info = names[id], keys.count >= (info.director ? 2 : 3) else { return nil }
            var seen = Set<String>()
            let ordered = keys.filter { seen.insert($0).inserted }.compactMap { index[$0] }.sorted { (stars[$0].year ?? 0) < (stars[$1].year ?? 0) }
            return Constellation(personId: id, name: info.name, director: info.director, stars: ordered)
        }
        return Array(list.sorted { $0.stars.count != $1.stars.count ? $0.stars.count > $1.stars.count : $0.personId < $1.personId }.prefix(maxConstellations))
    }

    /// Dokunulan noktaya en yakın yıldız.
    static func starAt(_ map: GalaxyMap, x: Double, y: Double, maxDistance: Double) -> Int? {
        map.stars.enumerated()
            .map { ($0.offset, ($0.element.x - x) * ($0.element.x - x) + ($0.element.y - y) * ($0.element.y - y)) }
            .filter { $0.1 <= maxDistance * maxDistance }
            .min { $0.1 < $1.1 }?.0
    }
}

// MARK: Seferler

enum ExpeditionKind: String, Codable { case nebula, brightStar, constellation }

/// Galaksi seferi: başlarken izlenmemiş hedeflerden `required` tanesi izlenince tamam (cihazda saklanır).
struct Expedition: Codable, Hashable, Identifiable {
    let id: String
    let kind: ExpeditionKind
    /// Tür kimliği, yapım adı ya da kişi adı.
    let subject: String
    var subjectId = 0
    var targets: [String]
    let required: Int
    var startedAt: Date?
    var completedAt: Date?

    func progress(_ watched: Set<String>) -> Int { min(targets.filter(watched.contains).count, required) }
    func isDone(_ watched: Set<String>) -> Bool { progress(watched) >= required }
}

enum Expeditions {
    static let maxActive = 3
    private static let nebulaRequired = 3

    static func available(_ map: GalaxyMap, taken: [Expedition]) -> [Expedition] {
        let takenIds = Set(taken.map(\.id))
        let nebulae = map.clusters.compactMap { c -> Expedition? in
            guard let genre = c.genre else { return nil }
            let fog = Recaps.stable(map.stars.filter { $0.fog && $0.genre == genre }) { $0.links > $1.links }
            guard fog.count >= nebulaRequired else { return nil }
            return Expedition(id: "nebula:\(genre)", kind: .nebula, subject: "\(genre)", subjectId: genre, targets: fog.map(\.key), required: nebulaRequired)
        }
        let bright = Recaps.stable(map.stars.filter(\.fog)) { $0.links > $1.links }.prefix(3).map { s in
            Expedition(id: "star:\(s.key)", kind: .brightStar, subject: s.title, subjectId: s.id, targets: [s.key], required: 1)
        }
        let constellations = map.constellations.filter(\.director).prefix(6).map { c in
            Expedition(id: "constellation:\(c.personId)", kind: .constellation, subject: c.name, subjectId: c.personId, targets: [], required: 1)
        }
        return (nebulae + bright + constellations).filter { !takenIds.contains($0.id) }
    }

    static func newlyCompleted(_ active: [Expedition], watched: Set<String>, now: Date) -> [Expedition] {
        active.filter { $0.completedAt == nil && !$0.targets.isEmpty && $0.isDone(watched) }.map { var e = $0; e.completedAt = now; return e }
    }
}

// MARK: Kartlar

enum Rarity: Int, CaseIterable { case common, uncommon, rare, epic, legendary }

struct CinemaCard: Hashable, Identifiable {
    let number: Int
    let key: String
    let id: Int
    let mediaType: String
    let title: String
    let year: Int?
    let poster: String?
    let rarity: Rarity
    let shiny: Bool
    let genres: [Int]
    let countries: [String]
    let obtainedAt: Date

    var ref: MediaRef { MediaRef(tmdbId: id, type: mediaType == "tv" ? .tv : .movie, title: title, posterPath: poster, year: year) }
}

enum AlbumKind: Hashable { case decade, genre, country }

struct CardAlbum: Hashable, Identifiable {
    let kind: AlbumKind
    let key: String
    let cards: [CinemaCard]
    let target: Int
    var id: String { "\(kind):\(key)" }
    var filled: Int { min(cards.count, target) }
    var complete: Bool { cards.count >= target }
}

enum Cards {
    static let decadeTarget = 10
    static let genreTarget = 12
    static let countryTarget = 8
    static let packSize = 5

    /// Oy sayısı eşikleri; dizilerde dörtte bir.
    static func rarity(voteCount: Int, mediaType: String) -> Rarity {
        let v = mediaType == "tv" ? voteCount * 4 : voteCount
        if v >= 10_000 { return .common }
        if v >= 2_000 { return .uncommon }
        if v >= 300 { return .rare }
        if v >= 50 { return .epic }
        return .legendary
    }

    /// İzlenen her yapım bir kart; bilgisi alınmamışın nadirliği o zamana dek yaygın.
    static func collection(_ watched: [WatchedTitle], _ profiles: [String: TitleProfile]) -> [CinemaCard] {
        watched.sorted { $0.firstWatchedAt < $1.firstWatchedAt }.enumerated().map { index, w in
            let p = profiles[w.key]
            return CinemaCard(
                number: index + 1, key: w.key, id: w.id, mediaType: w.mediaType,
                title: w.title.isEmpty ? p?.title ?? "" : w.title, year: w.year ?? p?.year, poster: w.poster ?? p?.poster,
                rarity: p.map { rarity(voteCount: $0.voteCount, mediaType: w.mediaType) } ?? .common,
                shiny: w.rewatched, genres: w.genres.isEmpty ? p?.genres ?? [] : w.genres,
                countries: w.countries.isEmpty ? p?.countries ?? [] : w.countries, obtainedAt: w.firstWatchedAt
            )
        }
    }

    /// Albümler: her on yıl, kartı olan her tür ve en çok kartı olan 12 ülke.
    static func albums(_ cards: [CinemaCard]) -> [CardAlbum] {
        let decades = Dictionary(grouping: cards.filter { $0.year != nil }) { $0.year! / 10 * 10 }
            .sorted { $0.key > $1.key }
            .map { CardAlbum(kind: .decade, key: "\($0.key)", cards: $0.value, target: decadeTarget) }
        func grouped(_ keys: (CinemaCard) -> [String]) -> [(String, [CinemaCard])] {
            var order: [String] = []
            var groups: [String: [CinemaCard]] = [:]
            for c in cards {
                var seen = Set<String>()
                for k in keys(c) where seen.insert(k).inserted {
                    if groups[k] == nil { order.append(k) }
                    groups[k, default: []].append(c)
                }
            }
            return Recaps.stable(order.map { ($0, groups[$0]!) }) { $0.1.count > $1.1.count }
        }
        let genres = grouped { $0.genres.map(String.init) }.map { CardAlbum(kind: .genre, key: $0.0, cards: $0.1, target: genreTarget) }
        let countries = grouped(\.countries).prefix(12).map { CardAlbum(kind: .country, key: $0.0, cards: $0.1, target: countryTarget) }
        return decades + genres + countries
    }

    /// Haftanın paketi: önerilerin ilk 60'ından haftaya göre sabit 5 yapım (Kotlin tohumuyla aynı).
    static func pack(weekId: Int, pool: [FactRec]) -> [FactRec] {
        var seen = Set<String>()
        let unique = Array(pool.filter { seen.insert($0.key).inserted }.prefix(60))
        return Array(KotlinRandom.shuffled(unique, seed: Int32(truncatingIfNeeded: weekId * 7919 + 13)).prefix(packSize))
    }
}

// MARK: Gazete

struct GazetteHeadline: Hashable {
    let key: String
    let id: Int
    let mediaType: String
    let title: String
    let poster: String?
    let minutes: Int
    let episodes: Int

    var ref: MediaRef { MediaRef(tmdbId: id, type: mediaType == "tv" ? .tv : .movie, title: title, posterPath: poster) }
}

struct WeekSummary {
    let weekStart: Date
    let issue: Int
    let minutes: Int
    let movies: Int
    let episodes: Int
    let activeDays: Int
    let headline: GazetteHeadline?
    let top: [GazetteHeadline]
    let newCountries: [String]
    let busiestDay: Date?
    let busiestMinutes: Int
}

struct GazetteRecommendation: Hashable {
    let rec: FactRec
    let because: String
    let score: Double
}

enum Gazette {
    static func summary(_ facts: [WatchFact], weekStart: Date, titles: [String: MediaRef], calendar: Calendar) -> WeekSummary {
        let end = calendar.date(byAdding: .day, value: 7, to: weekStart) ?? weekStart
        let period = facts.filter { $0.date >= weekStart && $0.date < end }
        let before = facts.filter { $0.date < weekStart }
        let firstWeek = facts.first.map { CalendarMath.weekStart($0.date, calendar: calendar) }
        let issue = firstWeek.map { (calendar.dateComponents([.day], from: $0, to: weekStart).day ?? 0) / 7 + 1 } ?? 1
        var order: [String] = []
        var groups: [String: [WatchFact]] = [:]
        for f in period {
            if groups[f.titleKey] == nil { order.append(f.titleKey) }
            groups[f.titleKey, default: []].append(f)
        }
        let top = Recaps.stable(order.compactMap { key -> GazetteHeadline? in
            guard let list = groups[key], let r = list.first?.record else { return nil }
            let ref = titles[key]
            return GazetteHeadline(key: key, id: r.tmdbId, mediaType: r.type.rawValue, title: ref?.title ?? "", poster: ref?.posterPath,
                                   minutes: list.reduce(0) { $0 + $1.record.minutes }, episodes: list.filter { !$0.isMovie }.count)
        }) { $0.minutes > $1.minutes }
        let seen = Set(before.flatMap(\.record.countries))
        var newCountries: [String] = []
        for c in period.flatMap(\.record.countries) where !seen.contains(c) && !newCountries.contains(c) { newCountries.append(c) }
        let byDay = Dictionary(grouping: period, by: \.date).mapValues { $0.reduce(0) { $0 + $1.record.minutes } }
        let busiest = byDay.max { $0.value != $1.value ? $0.value < $1.value : $0.key > $1.key }
        return WeekSummary(
            weekStart: weekStart, issue: max(1, issue), minutes: period.reduce(0) { $0 + $1.record.minutes },
            movies: period.filter(\.isMovie).count, episodes: period.filter { !$0.isMovie }.count, activeDays: byDay.count,
            headline: top.first, top: Array(top.prefix(5)), newCountries: newCountries,
            busiestDay: busiest?.key, busiestMinutes: busiest?.value ?? 0
        )
    }

    /// Son izlediklerine göre öneriler: yeni izlenene daha çok ağırlık, birden çok yapımın önerdiği öne çıkar.
    static func recommendations(recentKeys: [String], profiles: [String: TitleProfile], exclude: Set<String>,
                                recentCount: Int = 8, limit: Int = 12) -> [GazetteRecommendation] {
        var order: [String] = []
        var scores: [String: GazetteRecommendation] = [:]
        var seenKeys = Set<String>()
        let recent = recentKeys.filter { seenKeys.insert($0).inserted }.prefix(recentCount)
        for (rank, key) in recent.enumerated() {
            guard let source = profiles[key] else { continue }
            let weight = 1.0 / Double(rank + 1)
            for (position, rec) in source.recommendations.enumerated() where !exclude.contains(rec.key) {
                let add = weight * (1.0 - Double(position) / 40.0)
                if let old = scores[rec.key] {
                    scores[rec.key] = GazetteRecommendation(rec: old.rec, because: old.because, score: old.score + add)
                } else {
                    scores[rec.key] = GazetteRecommendation(rec: rec, because: source.title, score: add)
                    order.append(rec.key)
                }
            }
        }
        return Array(Recaps.stable(order.compactMap { scores[$0] }) { $0.score > $1.score }.prefix(limit))
    }

    /// Haftanın klasiği: önerilerden 1980 öncesi, haftaya göre sabit seçim.
    static func classic(_ pool: [FactRec], exclude: Set<String>, weekStart: Date) -> FactRec? {
        var seen = Set<String>()
        let candidates = pool.filter { ($0.year ?? 9999) < 1980 && !exclude.contains($0.key) && seen.insert($0.key).inserted }.sorted { $0.key < $1.key }
        guard !candidates.isEmpty else { return nil }
        let week = Int((weekStart.timeIntervalSince1970 / 86_400 / 7).rounded(.down))
        return candidates[((week % candidates.count) + candidates.count) % candidates.count]
    }
}
