import Foundation
import Testing
@testable import Alpflix

/// Fragman seçimi (Keşfet önizlemesi ve yapım sayfası; Aşama 8.6).
struct TrailerTests {
    private func detail(_ videos: String) throws -> TMDBDetail {
        let json = #"{"id": 1, "videos": {"results": ["# + videos + #"]}}"#
        return try JSONDecoder().decode(TMDBDetail.self, from: Data(json.utf8))
    }

    @Test func prefersTurkishOfficialTrailer() throws {
        let d = try detail(#"""
        {"key": "teaser", "site": "YouTube", "type": "Teaser", "iso6391": "tr", "official": true},
        {"key": "en", "site": "YouTube", "type": "Trailer", "iso6391": "en", "official": true},
        {"key": "tr", "site": "YouTube", "type": "Trailer", "iso6391": "tr", "official": false},
        {"key": "vimeo", "site": "Vimeo", "type": "Trailer", "iso6391": "tr", "official": true},
        {"key": "clip", "site": "YouTube", "type": "Clip", "iso6391": "tr", "official": true}
        """#)
        #expect(d.trailerKey == "tr")
        #expect(d.trailerURL?.absoluteString == "https://www.youtube.com/watch?v=tr")
    }

    @Test func noTrailer() throws {
        let d = try detail(#"{"key": "clip", "site": "YouTube", "type": "Clip", "iso6391": "en", "official": true}"#)
        #expect(d.trailerKey == nil)
        #expect(d.trailerURL == nil)
    }
}
