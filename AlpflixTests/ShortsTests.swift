import Foundation
import Testing
@testable import Alpflix

/// Kısa video seçimi ve harmanlama (Aşama 7.15; Android `ShortsTest` ile aynı kurallar).
struct ShortsTests {
    private func v(_ key: String, _ type: String, _ lang: String? = "en", site: String = "YouTube") -> ShortVideo {
        ShortVideo(key: key, site: site, type: type, name: nil, language: lang)
    }

    @Test func secim() throws {
        let clipFirst = try #require(Shorts.pick([v("t", "Trailer"), v("c", "Clip"), v("x", "Clip", site: "Vimeo")]))
        #expect(clipFirst.key == "c" && clipFirst.start == 0 && clipFirst.end == nil)
        let trailer = try #require(Shorts.pick([v("t", "Trailer")]))
        #expect(trailer.start == Shorts.trailerStart && trailer.end == Shorts.trailerStart + Shorts.trailerLength)
        #expect(Shorts.pick([v("tr", "Teaser", "tr"), v("en", "Teaser", "en")])?.key == "tr")
        #expect(Shorts.pick([v("a", "Teaser"), v("b", "Teaser")], seed: 3)?.key == "b") // 3 mod 2
        #expect(Shorts.pick([v("x", "Interview")]) == nil)
    }

    @Test func harmanlama() {
        let out = Shorts.interleave([["a", "b", "c"], ["x", "a"], ["y"]], key: { $0 }, exclude: ["c"])
        #expect(out == ["a", "x", "y", "b"])
    }
}
