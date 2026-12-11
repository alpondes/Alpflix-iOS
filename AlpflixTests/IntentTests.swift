import Foundation
import Testing
@testable import Alpflix

/// Kestirmeler ve Spotlight: kütüphanede arama (Aşama 9.2).
struct IntentTests {
    private func ref(_ id: Int, _ title: String, _ type: MediaType = .tv) -> MediaRef {
        MediaRef(tmdbId: id, type: type, title: title, posterPath: nil, backdropPath: nil, year: 2020)
    }

    @Test func matchesIgnoringTurkishCaseAndAccents() {
        let refs = [ref(1, "Kuruluş Osman"), ref(2, "Diriliş Ertuğrul"), ref(3, "Ilık Rüzgâr"), ref(4, "Osmanlı'da Bir Gün", .movie)]
        #expect(IntentSearch.match(refs, query: "osman").map(\.tmdbId) == [4, 1])
        #expect(IntentSearch.match(refs, query: "DIRILIS").map(\.tmdbId) == [2])
        #expect(IntentSearch.match(refs, query: "ılık").map(\.tmdbId) == [3])
        #expect(IntentSearch.match(refs, query: "ruzgar").map(\.tmdbId) == [3])
        #expect(IntentSearch.match(refs, query: "  ").isEmpty)
    }

    @Test func entityFromRef() {
        let e = TitleEntity(ref(1399, "Game of Thrones"))
        #expect(e.id == "tv:1399")
        #expect(e.isSeries && e.year == 2020)
        #expect(!TitleEntity(ref(27205, "Inception", .movie)).isSeries)
    }
}
