import Foundation
import Testing
@testable import Alpflix

/// Ödül arşivi ve gerçek hikâyesi ayrıştırıcıları (Aşama 7.12; Android `AwardsTest` / `TrueStoryTest` ile aynı davranış).
struct AwardsTests {
    private func sparql(_ rows: [[String: String]]) -> Data {
        let bindings = rows.map { row in row.mapValues { ["type": "literal", "value": $0] } }
        return try! JSONSerialization.data(withJSONObject: ["results": ["bindings": bindings]])
    }

    @Test func kayitlarVeAdKurali() {
        let data = sparql([
            ["award": "http://www.wikidata.org/entity/Q102427", "awardLabel": "En İyi Film Akademi Ödülü", "filmLabel": "Parazit",
             "filmEn": "Parasite", "tmdbMovie": "496243", "won": "true", "date": "2020-02-09T00:00:00Z"],
            ["award": "http://www.wikidata.org/entity/Q102427", "awardLabel": "En İyi Film Akademi Ödülü", "filmLabel": "Parazit",
             "filmEn": "Parasite", "tmdbMovie": "496243", "won": "false", "date": "2020-02-09T00:00:00Z"],
            ["award": "http://www.wikidata.org/entity/Q102427", "awardLabel": "En İyi Film Akademi Ödülü", "filmLabel": "Kış Uykusu",
             "filmEn": "Winter Sleep", "trLang": "true", "tmdbMovie": "265180", "won": "false", "cdate": "2015-02-22T00:00:00Z"],
            ["award": "http://www.wikidata.org/entity/Q1", "filmLabel": "Q999", "tmdbMovie": "1", "won": "true"],
        ])
        let records = Awards.parse(.oscar, data)
        #expect(records.count == 2)
        #expect(records[0].title == "Parasite")
        #expect(records[0].won) // aynı yıl aday ve kazanan → kazanan
        #expect(records[0].year == 2020)
        #expect(records[1].title == "Kış Uykusu") // Türk yapımı özgün adıyla
        #expect(records[1].year == 2015)
        #expect(Awards.yearOf("-0050-01-01T00:00:00Z") == -50)
    }

    private func record(_ award: String, _ id: Int, _ year: Int, won: Bool, name: String? = nil) -> AwardRecord {
        AwardRecord(body: .oscar, awardId: award, awardLabel: award, awardName: name, mediaType: "movie", tmdbId: id, title: "\(id)", year: year, won: won)
    }

    @Test func kategoriBaskiVeAvlar() {
        let best = "Academy Award for Best Picture"
        var records: [AwardRecord] = []
        for (i, year) in [1991, 1994, 1997, 2003, 2005, 2008].enumerated() {
            records.append(record("Q1", i + 1, year, won: true, name: best))
            records.append(record("Q1", 100 + i, year, won: false, name: best))
        }
        records.append(record("Q2", 50, 2008, won: true))
        let categories = Awards.categories(records, .oscar)
        #expect(categories.first?.awardId == "Q1")
        #expect(categories.first?.headline == true)
        let editions = Awards.editions(records, awardId: "Q1")
        #expect(editions.first?.year == 2008)
        #expect(editions.first?.winners.count == 1)
        let hunts = Awards.hunts(records, .oscar, watched: ["movie:1", "movie:2"])
        #expect(hunts.first?.kind == .allWinners)
        #expect(hunts.first?.total == 6)
        #expect(hunts.first?.watched == 2)
        #expect(hunts.contains { $0.kind == .decadeWinners && $0.decade == 1990 })
        #expect(hunts.contains { $0.kind == .recentNominees })
        let title = Awards.forTitle(records, key: "movie:1")
        #expect(title.count == 1 && title[0].won)
    }

    @Test func sezon() {
        #expect(AwardBody.oscar.ceremonyYear(year: 2027, month: 2, day: 1) == 2027)
        #expect(AwardBody.oscar.ceremonyYear(year: 2027, month: 6, day: 1) == nil)
        #expect(AwardBody.goldenGlobe.ceremonyYear(year: 2026, month: 12, day: 11) == 2027)
        #expect(AwardBody.goldenGlobe.ceremonyYear(year: 2027, month: 1, day: 5) == 2027)
        let records = [record("Q1", 1, 2026, won: false), record("Q1", 2, 2026, won: true), record("Q1", 3, 2020, won: true)]
        let lineup = Awards.seasonLineup(records, .oscar, ceremonyYear: 2027)
        #expect(lineup?.year == 2026)
        #expect(lineup?.items.first?.tmdbId == 2)
        #expect(AwardBody.allCases.allSatisfy { L.awardBodyNames[$0.rawValue] != nil })
    }

    @Test func gercekHikaye() {
        #expect(TrueStory.isBasedOnTrueStory(["Based on True Story"]))
        #expect(TrueStory.worthAsking(keywords: [], genreIds: [36]))
        #expect(!TrueStory.worthAsking(keywords: ["space"], genreIds: [878]))
        let data = sparql([
            ["subject": "http://www.wikidata.org/entity/Q7186", "subjectLabel": "Marie Curie", "kind": "event", "enTitle": "Marie Curie"],
            ["subject": "http://www.wikidata.org/entity/Q7186", "subjectLabel": "Marie Curie", "kind": "person", "trTitle": "Marie Curie", "biopic": "true"],
            ["subject": "http://www.wikidata.org/entity/Q362", "subjectLabel": "II. Dünya Savaşı", "kind": "event", "enTitle": "World War II"],
            ["subject": "http://www.wikidata.org/entity/Q5", "subjectLabel": "Maddesiz", "kind": "event"],
        ])
        let facts = TrueStory.parse(data)
        #expect(facts.biopic)
        #expect(facts.subjects.map(\.label) == ["Marie Curie", "II. Dünya Savaşı"])
        #expect(facts.subjects.first?.kind == .person)
        #expect(facts.subjects.first?.articles.first?.lang == "tr")
    }
}
