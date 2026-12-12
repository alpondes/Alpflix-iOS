import Foundation

// Ödül arşivi ve ödül sezonu (Aşama 7.12; Android `domain/awards` ile aynı): kurumların kazanan ve adayları Wikidata'dan
// (SPARQL). Müzik ödülleri (Grammy, film şarkıları) Android'de Apple Music kimlikleriyle çalışır; iPhone'da müzik yok,
// o yüzden yalnız film ve dizi kurumları.

struct MonthDayValue: Comparable, Hashable, Codable {
    let month: Int
    let day: Int
    static func < (a: MonthDayValue, b: MonthDayValue) -> Bool { (a.month, a.day) < (b.month, b.day) }
}

enum AwardBody: String, CaseIterable, Codable, Identifiable {
    case oscar = "OSCAR", goldenGlobe = "GOLDEN_GLOBE", bafta = "BAFTA", berlin = "BERLIN", cannes = "CANNES"
    case venice = "VENICE", emmy = "EMMY", altinPortakal = "ALTIN_PORTAKAL"

    var id: String { rawValue }

    /// Kurumu ve kategorilerini bulmak için İngilizce Vikipedi madde adları.
    var anchors: [String] {
        switch self {
        case .oscar: return ["Academy Awards", "Academy of Motion Picture Arts and Sciences", "Academy Award for Best Picture"]
        case .goldenGlobe: return ["Golden Globe Awards", "Golden Globe Award for Best Motion Picture – Drama", "Golden Globe Award for Best Motion Picture - Drama"]
        case .bafta: return ["British Academy Film Awards", "BAFTA Award for Best Film"]
        case .berlin: return ["Berlin International Film Festival", "Golden Bear"]
        case .cannes: return ["Cannes Film Festival", "Palme d'Or"]
        case .venice: return ["Venice Film Festival", "Golden Lion"]
        case .emmy: return ["Primetime Emmy Awards", "Primetime Emmy Award for Outstanding Drama Series"]
        case .altinPortakal: return ["Antalya Golden Orange Film Festival", "Golden Orange Award for Best Film"]
        }
    }

    /// Kurumun baş ödülü.
    var headlines: [String] {
        switch self {
        case .oscar: return ["Academy Award for Best Picture"]
        case .goldenGlobe: return ["Golden Globe Award for Best Motion Picture – Drama", "Golden Globe Award for Best Motion Picture - Drama"]
        case .bafta: return ["BAFTA Award for Best Film"]
        case .berlin: return ["Golden Bear"]
        case .cannes: return ["Palme d'Or"]
        case .venice: return ["Golden Lion"]
        case .emmy: return ["Primetime Emmy Award for Outstanding Drama Series"]
        case .altinPortakal: return ["Golden Orange Award for Best Film"]
        }
    }

    /// Sezon: adayların açıklanmasından törenden biraz sonrasına kadar.
    var season: (start: MonthDayValue, end: MonthDayValue) {
        switch self {
        case .oscar: return (.init(month: 1, day: 15), .init(month: 4, day: 10))
        case .goldenGlobe: return (.init(month: 12, day: 1), .init(month: 2, day: 10))
        case .bafta: return (.init(month: 1, day: 10), .init(month: 3, day: 10))
        case .berlin: return (.init(month: 1, day: 20), .init(month: 3, day: 15))
        case .cannes: return (.init(month: 4, day: 10), .init(month: 6, day: 20))
        case .venice: return (.init(month: 7, day: 20), .init(month: 10, day: 1))
        case .emmy: return (.init(month: 7, day: 10), .init(month: 10, day: 15))
        case .altinPortakal: return (.init(month: 9, day: 1), .init(month: 11, day: 15))
        }
    }

    var name: String { L.awardBodyNames[rawValue] ?? rawValue }

    /// Bugün sezon içindeyse törenin yılı, değilse nil.
    func ceremonyYear(year: Int, month: Int, day: Int) -> Int? {
        let today = MonthDayValue(month: month, day: day)
        let (start, end) = season
        if end < start {
            if today >= start { return year + 1 }
            if today <= end { return year }
            return nil
        }
        return today >= start && today <= end ? year : nil
    }
}

/// Bir yapımın bir ödüldeki adaylığı ya da kazanımı; `key` "movie:603" / "tv:1396".
struct AwardRecord: Codable, Hashable {
    let body: AwardBody
    let awardId: String
    let awardLabel: String
    var awardName: String?
    let mediaType: String
    let tmdbId: Int
    let title: String
    let year: Int?
    let won: Bool

    var key: String { "\(mediaType):\(tmdbId)" }
    var ref: MediaRef { MediaRef(tmdbId: tmdbId, type: mediaType == "tv" ? .tv : .movie, title: title, year: year) }
}

struct AwardInfo: Hashable {
    let id: String
    let label: String
    let enName: String?
}

struct AwardEdition: Hashable {
    let year: Int
    let winners: [AwardRecord]
    let nominees: [AwardRecord]
}

struct AwardCategory: Hashable, Identifiable {
    let awardId: String
    let label: String
    let headline: Bool
    let count: Int
    var id: String { awardId }
}

enum HuntKind: Hashable { case allWinners, decadeWinners, recentNominees }

/// Ödül avı: hedef yapımların kaçını izlediğin.
struct AwardHunt: Hashable, Identifiable {
    let id: String
    let body: AwardBody
    let kind: HuntKind
    let awardLabel: String
    var decade: Int?
    let targets: [AwardRecord]
    let watched: Int

    var total: Int { targets.count }
    var done: Bool { total > 0 && watched >= total }
}

enum Awards {
    static let endpoint = URL(string: "https://query.wikidata.org/sparql")!
    static let awardBatch = 40
    private static let recentEditions = 5
    private static let minDecade = 3

    private static func literal(_ text: String) -> String {
        "\"" + text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\"@en"
    }

    /// 1. adım: kurumun ödülleri ve adları.
    static func awardsSparql(_ body: AwardBody) -> String {
        """
        SELECT DISTINCT ?award ?awardLabel ?enName WHERE {
          VALUES ?anchorName { \(body.anchors.map(literal).joined(separator: " ")) }
          ?anchorArticle schema:about ?anchor ; schema:isPartOf <https://en.wikipedia.org/> ; schema:name ?anchorName .
          ?award (wdt:P31|wdt:P279|wdt:P361|wdt:P1027)? ?anchor .
          OPTIONAL { ?awardArticle schema:about ?award ; schema:isPartOf <https://en.wikipedia.org/> ; schema:name ?enName }
          SERVICE wikibase:label { bd:serviceParam wikibase:language "tr,en". }
        }
        """
    }

    /// 2. adım: verilen ödüllerin kazanan (P166) ve aday (P1411) yapımları; TMDB kimliği olanlar.
    static func recordsSparql(_ awardIds: [String]) -> String {
        """
        SELECT ?film ?filmLabel ?filmEn ?trLang ?trCountry ?tmdbMovie ?tmdbTv ?award ?won ?date ?cdate WHERE {
          VALUES ?award { \(awardIds.map { "wd:\($0)" }.joined(separator: " ")) }
          { ?st ps:P166 ?award . ?film p:P166 ?st . BIND(true AS ?won) }
          UNION
          { ?st ps:P1411 ?award . ?film p:P1411 ?st . BIND(false AS ?won) }
          { ?film wdt:P4947 ?tmdbMovie } UNION { ?film wdt:P4983 ?tmdbTv }
          OPTIONAL { ?film rdfs:label ?filmEn . FILTER(LANG(?filmEn) = "en") }
          OPTIONAL { ?film wdt:P364 wd:Q256 . BIND(true AS ?trLang) }
          OPTIONAL { ?film wdt:P495 wd:Q43 . BIND(true AS ?trCountry) }
          OPTIONAL { ?st pq:P585 ?date }
          OPTIONAL { ?st pq:P805 ?cer . ?cer wdt:P585 ?cdate }
          SERVICE wikibase:label { bd:serviceParam wikibase:language "tr,en". }
        }
        """
    }

    /// SPARQL JSON satırları: ad → değer.
    static func rows(_ data: Data) -> [[String: String]] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let results = root["results"] as? [String: Any],
              let bindings = results["bindings"] as? [[String: Any]] else { return [] }
        return bindings.map { row in
            var out: [String: String] = [:]
            for (name, value) in row {
                if let v = (value as? [String: Any])?["value"] as? String { out[name] = v }
            }
            return out
        }
    }

    static func isQid(_ text: String) -> Bool {
        text.count > 1 && text.first == "Q" && text.dropFirst().allSatisfy(\.isNumber)
    }

    static func parseAwards(_ data: Data) -> [AwardInfo] {
        var seen = Set<String>()
        return rows(data).compactMap { v -> AwardInfo? in
            guard let id = v["award"]?.split(separator: "/").last.map(String.init), isQid(id) else { return nil }
            let label = v["awardLabel"].flatMap { isQid($0) ? nil : $0 } ?? v["enName"]
            guard let label else { return nil }
            return AwardInfo(id: id, label: label, enName: v["enName"])
        }
        .filter { seen.insert($0.id).inserted }
    }

    /// Ad kuralı: Türk yapımı (dil ya da ülke) ya da İngilizce etiketi yoksa etiket, diğerleri İngilizce.
    private static func displayTitle(_ v: [String: String], _ label: String) -> String {
        if v["trLang"] == "true" || v["trCountry"] == "true" { return label }
        if let en = v["filmEn"], !en.trimmingCharacters(in: .whitespaces).isEmpty { return en }
        return label
    }

    /// Aynı yıl hem aday hem kazanan görünen yapım kazanan sayılır.
    static func parse(_ body: AwardBody, _ data: Data, awards: [String: AwardInfo] = [:]) -> [AwardRecord] {
        var out: [String: AwardRecord] = [:]
        var order: [String] = []
        for v in rows(data) {
            let mediaType: String
            let tmdbId: Int
            if let m = v["tmdbMovie"].flatMap({ Int($0) }) {
                mediaType = "movie"; tmdbId = m
            } else if let t = v["tmdbTv"].flatMap({ Int($0) }) {
                mediaType = "tv"; tmdbId = t
            } else { continue }
            guard let awardId = v["award"]?.split(separator: "/").last.map(String.init),
                  let rawTitle = v["filmLabel"], !isQid(rawTitle) else { continue }
            let info = awards[awardId]
            let enName = v["enName"] ?? info?.enName
            guard let awardLabel = v["awardLabel"].flatMap({ isQid($0) ? nil : $0 }) ?? info?.label ?? enName else { continue }
            let year = (v["date"] ?? v["cdate"]).flatMap(yearOf)
            let won = v["won"] == "true"
            let record = AwardRecord(body: body, awardId: awardId, awardLabel: awardLabel, awardName: enName, mediaType: mediaType,
                                     tmdbId: tmdbId, title: displayTitle(v, rawTitle), year: year, won: won)
            let id = "\(awardId)|\(record.key)|\(year.map(String.init) ?? "")"
            if let old = out[id] {
                if won && !old.won { out[id] = record }
            } else {
                out[id] = record
                order.append(id)
            }
        }
        return order.compactMap { out[$0] }
    }

    /// "2024-03-10T00:00:00Z" ya da "-0050-…" → yıl.
    static func yearOf(_ date: String) -> Int? {
        let negative = date.hasPrefix("-")
        let digits = String((negative ? date.dropFirst() : Substring(date)).prefix { $0.isNumber })
        guard let y = Int(digits) else { return nil }
        return negative ? -y : y
    }

    /// Baş ödül: Vikipedi adı eşleşen; yoksa en çok kazananı olan.
    static func headlineAward(_ records: [AwardRecord], _ body: AwardBody) -> String? {
        let mine = records.filter { $0.body == body }
        if let hit = mine.first(where: { $0.awardName.map(body.headlines.contains) ?? false }) { return hit.awardId }
        let counts = Dictionary(grouping: mine.filter(\.won), by: \.awardId).mapValues(\.count)
        return counts.max { $0.value != $1.value ? $0.value < $1.value : $0.key > $1.key }?.key
    }

    static func categories(_ records: [AwardRecord], _ body: AwardBody) -> [AwardCategory] {
        let headline = headlineAward(records, body)
        var order: [String] = []
        var groups: [String: [AwardRecord]] = [:]
        for r in records where r.body == body {
            if groups[r.awardId] == nil { order.append(r.awardId) }
            groups[r.awardId, default: []].append(r)
        }
        let list = order.map { id in AwardCategory(awardId: id, label: groups[id]![0].awardLabel, headline: id == headline, count: groups[id]!.count) }
        return Recaps.stable(list) { a, b in a.headline != b.headline ? a.headline : a.count > b.count }
    }

    static func editions(_ records: [AwardRecord], awardId: String) -> [AwardEdition] {
        let mine = records.filter { $0.awardId == awardId && $0.year != nil }
        return Dictionary(grouping: mine) { $0.year! }.map { year, list in
            let winners = unique(list.filter(\.won))
            let winnerKeys = Set(winners.map(\.key))
            return AwardEdition(year: year, winners: winners, nominees: unique(list.filter { !$0.won && !winnerKeys.contains($0.key) }))
        }
        .sorted { $0.year > $1.year }
    }

    private static func unique(_ list: [AwardRecord]) -> [AwardRecord] {
        var seen = Set<String>()
        return list.filter { seen.insert($0.key).inserted }
    }

    /// Bir yapımın ödül ve adaylıkları: kazanılanlar önde, yeniden eskiye.
    static func forTitle(_ records: [AwardRecord], key: String) -> [AwardRecord] {
        var seen = Set<String>()
        let list = records.filter { $0.key == key }.filter { seen.insert("\($0.awardId)|\($0.year ?? 0)|\($0.won)").inserted }
        return Recaps.stable(list) { a, b in a.won != b.won ? a.won : (a.year ?? 0) > (b.year ?? 0) }
    }

    /// Ödül avları: baş ödülün tüm kazananları, en az 3 kazananlı her on yıl, son 5 törenin adayları.
    static func hunts(_ records: [AwardRecord], _ body: AwardBody, watched: Set<String>) -> [AwardHunt] {
        guard let headline = headlineAward(records, body) else { return [] }
        let main = records.filter { $0.awardId == headline }
        guard let label = main.first?.awardLabel else { return [] }
        func count(_ list: [AwardRecord]) -> Int { list.filter { watched.contains($0.key) }.count }
        let winners = unique(main.filter(\.won)).enumerated().sorted { a, b in
            (a.element.year ?? 0) != (b.element.year ?? 0) ? (a.element.year ?? 0) > (b.element.year ?? 0) : a.offset < b.offset
        }.map(\.element)
        var out: [AwardHunt] = []
        if !winners.isEmpty {
            out.append(AwardHunt(id: "\(body.rawValue):all", body: body, kind: .allWinners, awardLabel: label, targets: winners, watched: count(winners)))
        }
        let byDecade = Dictionary(grouping: winners.filter { $0.year != nil }) { Int((Double($0.year!) / 10).rounded(.down)) * 10 }
        for decade in byDecade.keys.sorted(by: >) {
            let list = byDecade[decade]!
            guard list.count >= minDecade else { continue }
            out.append(AwardHunt(id: "\(body.rawValue):\(decade)", body: body, kind: .decadeWinners, awardLabel: label, decade: decade, targets: list, watched: count(list)))
        }
        let recentYears = Set(Array(Set(main.compactMap(\.year))).sorted(by: >).prefix(recentEditions))
        let recent = unique(Recaps.stable(main.filter { $0.year.map(recentYears.contains) ?? false }) { a, b in
            a.year != b.year ? (a.year ?? 0) > (b.year ?? 0) : (a.won && !b.won)
        })
        if recent.count > winners.filter({ $0.year.map(recentYears.contains) ?? false }).count {
            out.append(AwardHunt(id: "\(body.rawValue):recent", body: body, kind: .recentNominees, awardLabel: label, targets: recent, watched: count(recent)))
        }
        return out
    }

    /// Sezonu süren kurumlar ve tören yılları.
    static func activeSeasons(year: Int, month: Int, day: Int) -> [(body: AwardBody, year: Int)] {
        AwardBody.allCases.compactMap { body in body.ceremonyYear(year: year, month: month, day: day).map { (body: body, year: $0) } }
    }

    /// Sezon listesi: tören yılına (ya da önceki yıla) ait en son törende yer alanlar, kazananlar önde.
    static func seasonLineup(_ records: [AwardRecord], _ body: AwardBody, ceremonyYear: Int) -> (year: Int, items: [AwardRecord])? {
        let mine = records.filter { $0.body == body && $0.year.map { ($0 >= ceremonyYear - 1) && ($0 <= ceremonyYear) } == true }
        guard let year = mine.compactMap(\.year).max() else { return nil }
        let list = unique(Recaps.stable(mine.filter { $0.year == year }) { a, b in a.won && !b.won })
        return list.isEmpty ? nil : (year, list)
    }
}

// MARK: Gerçek hikâyesi (Android `TrueStory` ile aynı)

enum StoryKind: Int, Hashable { case person = 0, event = 1, organization = 2 }

struct StorySubject: Hashable {
    let qid: String
    let label: String
    let description: String?
    let kind: StoryKind
    /// (dil, Vikipedi madde adı), önce Türkçe.
    let articles: [(lang: String, title: String)]

    static func == (a: StorySubject, b: StorySubject) -> Bool { a.qid == b.qid && a.kind == b.kind }
    func hash(into hasher: inout Hasher) { hasher.combine(qid) }
}

struct StoryFacts {
    let subjects: [StorySubject]
    let biopic: Bool
}

enum TrueStory {
    static let maxSubjects = 4
    static let genreDocumentary = 99
    private static let historyGenres: Set<Int> = [36, 10752, 10768]
    private static let keywords: Set<String> = [
        "based on true story", "based on a true story", "based on true events", "based on real events", "based on actual events",
        "biography", "biopic", "docudrama", "true crime", "based on memoir or autobiography", "based on memoir", "autobiography",
    ]

    static func isBasedOnTrueStory(_ names: [String]) -> Bool {
        names.contains { k in
            let name = k.trimmingCharacters(in: .whitespaces).lowercased()
            return keywords.contains(name) || name.contains("true story")
        }
    }

    static func worthAsking(keywords names: [String], genreIds: [Int]) -> Bool {
        isBasedOnTrueStory(names) || genreIds.contains { $0 == genreDocumentary || historyGenres.contains($0) }
    }

    static func subjectsSparql(type: MediaType, tmdbId: Int) -> String {
        let property = type == .tv ? "P4983" : "P4947"
        return """
        SELECT ?subject ?subjectLabel ?subjectDescription ?kind ?trTitle ?enTitle ?biopic WHERE {
          ?film wdt:\(property) "\(tmdbId)" .
          OPTIONAL { ?film wdt:P136 wd:Q645928 . BIND(true AS ?biopic) }
          OPTIONAL {
            { ?film wdt:P921 ?subject } UNION { ?film wdt:P144 ?work . ?work wdt:P921 ?subject }
            { ?subject wdt:P31 wd:Q5 . BIND("person" AS ?kind) }
            UNION { ?subject wdt:P31/wdt:P279* wd:Q1190554 . hint:Prior hint:gearing "forward" . BIND("event" AS ?kind) }
            UNION { ?subject wdt:P31/wdt:P279* wd:Q43229 . hint:Prior hint:gearing "forward" . BIND("organization" AS ?kind) }
            OPTIONAL { ?tr schema:about ?subject ; schema:isPartOf <https://tr.wikipedia.org/> ; schema:name ?trTitle }
            OPTIONAL { ?en schema:about ?subject ; schema:isPartOf <https://en.wikipedia.org/> ; schema:name ?enTitle }
          }
          SERVICE wikibase:label { bd:serviceParam wikibase:language "tr,en". }
        } LIMIT 60
        """
    }

    /// Vikipedi maddesi olan özneler: önce kişiler, sonra olaylar ve kurumlar.
    static func parse(_ data: Data) -> StoryFacts {
        var biopic = false
        var subjects: [String: StorySubject] = [:]
        var order: [String] = []
        for v in Awards.rows(data) {
            if v["biopic"] == "true" { biopic = true }
            guard let qid = v["subject"]?.split(separator: "/").last.map(String.init) else { continue }
            let kind: StoryKind
            switch v["kind"] {
            case "person": kind = .person
            case "event": kind = .event
            case "organization": kind = .organization
            default: continue
            }
            guard let label = v["subjectLabel"], !Awards.isQid(label) else { continue }
            var articles: [(lang: String, title: String)] = []
            if let tr = v["trTitle"] { articles.append((lang: "tr", title: tr)) }
            if let en = v["enTitle"] { articles.append((lang: "en", title: en)) }
            guard !articles.isEmpty else { continue }
            let description = v["subjectDescription"].flatMap { $0.trimmingCharacters(in: .whitespaces).isEmpty ? nil : $0 }
            if let old = subjects[qid] {
                if kind.rawValue < old.kind.rawValue { subjects[qid] = StorySubject(qid: qid, label: label, description: description, kind: kind, articles: articles) }
            } else {
                subjects[qid] = StorySubject(qid: qid, label: label, description: description, kind: kind, articles: articles)
                order.append(qid)
            }
        }
        let ordered = Recaps.stable(order.compactMap { subjects[$0] }) { $0.kind.rawValue < $1.kind.rawValue }
        return StoryFacts(subjects: Array(ordered.prefix(maxSubjects)), biopic: biopic)
    }
}
