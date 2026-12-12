import Foundation
import Testing
@testable import Alpflix

/// Ekstralar seçimi (Aşama 8.7).
struct ExtrasTests {
    private func v(_ key: String, _ type: String, _ lang: String = "en", official: Bool = true, site: String = "YouTube", name: String? = nil) -> TMDBVideo {
        TMDBVideo(key: key, site: site, type: type, iso6391: lang, official: official, name: name)
    }

    @Test func picksExtrasInOrder() {
        let videos = [
            v("t", "Trailer"), v("c", "Clip"), v("f", "Featurette"), v("b", "Behind the Scenes", official: false),
            v("btr", "Behind the Scenes", "tr", official: false), v("x", "Bloopers"), v("o", "Opening Credits"),
            v("vimeo", "Featurette", site: "Vimeo"), v("f", "Featurette"), v("tz", "Teaser"),
        ]
        // Fragman ve teaser yok; tür sırası, sonra Türkçe, sonra resmî; aynı anahtar bir kez.
        #expect(Extras.pick(videos).map(\.key) == ["btr", "b", "f", "x", "c", "o"])
    }

    @Test func limitsCount() {
        let many = (0..<30).map { v("k\($0)", "Clip") }
        #expect(Extras.pick(many).count == Extras.limit)
        #expect(Extras.pick(many).first?.key == "k0")
    }

    @Test func labels() {
        #expect(Extras.label(v("a", "Clip", name: "Deleted Scene: Bridge")) == L.extrasDeleted)
        #expect(Extras.label(v("a", "Clip", name: "Opening")) == L.shortsTypeClip)
        #expect(Extras.label(v("a", "Featurette")) == L.extrasFeaturette)
        #expect(Extras.label(v("a", "Behind the Scenes")) == L.shortsTypeBehind)
        #expect(Extras.thumbnail("abc")?.absoluteString == "https://i.ytimg.com/vi/abc/mqdefault.jpg")
    }
}
