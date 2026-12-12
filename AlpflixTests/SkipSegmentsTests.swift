import Foundation
import Testing
@testable import Alpflix

/// TheIntroDB v4 ve introdb.app cevapları (Android `SkipSegmentsTest` ile aynı örnekler).
struct SkipSegmentsTests {
    let sample = Data("""
    {"tmdb_id":1399,"season":7,"episode":1,
     "intro":[{"start_ms":null,"end_ms":14600}],"recap":[{"start_ms":20000,"end_ms":50000}],
     "credits":[{"start_ms":1267233,"end_ms":null}],"preview":[]}
    """.utf8)

    @Test func parcalarVeBosDegerler() {
        let s = SkipSegments.parse(sample, season: 7, episode: 1)
        #expect(s.map(\.kind) == [.intro, .recap, .credits])
        #expect(s[0].start() == 0)
        #expect(s[2].end(1_300_000) == 1_300_000)
        #expect(SkipSegments.active(s, position: 5_000, duration: 1_300_000)?.kind == .intro)
        #expect(SkipSegments.active(s, position: 16_000, duration: 1_300_000) == nil)
        #expect(SkipSegments.active(s, position: 1_280_000, duration: 1_300_000)?.kind == .credits)
    }

    @Test func yanlisBolumVeBozukCevap() {
        #expect(SkipSegments.parse(sample, season: 7, episode: 2).isEmpty)
        #expect(SkipSegments.parse(Data("<html>".utf8), season: nil, episode: nil).isEmpty)
        #expect(SkipSegments.parse(Data(#"{"intro":[{"start_ms":5000,"end_ms":1000}]}"#.utf8), season: nil, episode: nil).isEmpty)
    }

    @Test func jenerikBaslangiciVeAdres() {
        let s = SkipSegments.parse(sample, season: 7, episode: 1)
        #expect(SkipSegments.creditsStart(s, duration: 1_300_000) == 1_267_233)
        #expect(SkipSegments.creditsStart(s, duration: 2_600_000) == nil)
        #expect(SkipSegments.url(tmdbId: 615, season: 7, episode: 1)?.absoluteString == "https://api.theintrodb.org/v4/media?tmdb_id=615&season=7&episode=1")
        #expect(SkipSegments.url(tmdbId: 27205, season: nil, episode: nil)?.absoluteString == "https://api.theintrodb.org/v4/media?tmdb_id=27205")
    }

    @Test func introdbAppIkinciKaynak() {
        let body = Data("""
        {"imdb_id":"tt0903747","season":1,"episode":2,"intro":{"start_ms":3000,"end_ms":45000},
         "recap":null,"outro":{"start_ms":2700000,"end_ms":2820000},"post_credits":{"start_ms":2830000,"end_ms":2900000}}
        """.utf8)
        let second = SkipSegments.parseIntroDb(body)
        #expect(second.map(\.kind) == [.intro, .credits])
        #expect(SkipSegments.parseIntroDb(Data(#"{"intro":null,"recap":null,"outro":null}"#.utf8)).isEmpty)
        #expect(SkipSegments.parseIntroDb(Data(#"{"intro":{"start_ms":0,"end_ms":null}}"#.utf8)).isEmpty)
        let primary = [SkipSegment(kind: .intro, startMs: 0, endMs: 10_000)]
        let merged = SkipSegments.merge(primary, second)
        #expect(merged.map(\.kind) == [.intro, .credits])
        #expect(merged[0].endMs == 10_000)
        #expect(SkipSegments.incomplete(primary))
        #expect(SkipSegments.introDbURL(imdbId: "tt0903747", season: 1, episode: 2)?.absoluteString == "https://api.introdb.app/segments?imdb_id=tt0903747&season=1&episode=2")
        #expect(SkipSegments.introDbURL(imdbId: "tt1375666", season: nil, episode: nil)?.absoluteString == "https://api.introdb.app/segments?imdb_id=tt1375666&is_movie=true")
        #expect(SkipSegments.introDbURL(imdbId: "", season: 1, episode: 2) == nil)
    }
}
