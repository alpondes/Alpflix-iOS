import Foundation
import Testing
@testable import Alpflix

/// Film müzikleri: iTunes ayrıştırma ve albüm seçimi (Aşama 7.13; Android `SoundtracksTest` ile aynı kurallar).
struct SoundtrackTests {
    private func data(_ results: [[String: Any]]) -> Data { try! JSONSerialization.data(withJSONObject: ["results": results]) }

    private func album(_ id: Int, _ name: String, year: Int, tracks: Int = 10) -> [String: Any] {
        ["wrapperType": "collection", "collectionId": id, "collectionName": name, "artistName": "Hans Zimmer",
         "artworkUrl100": "https://a/100x100bb.jpg", "releaseDate": "\(year)-03-01T08:00:00Z", "trackCount": tracks]
    }

    @Test func albumSecimi() {
        let albums = Soundtracks.albums(data([
            album(1, "Dune: Part Two (Original Motion Picture Soundtrack)", year: 2024),
            album(2, "Dune (Original Motion Picture Soundtrack)", year: 2021),
            album(3, "Dunes of Arrakis", year: 2024),
            album(4, "Dune: Part Two (Songs Inspired By)", year: 2024),
            ["wrapperType": "artist", "artistId": 9],
        ]))
        #expect(albums.count == 4)
        #expect(albums[0].artwork?.absoluteString == "https://a/600x600bb.jpg")
        let picked = Soundtracks.match(albums, titles: ["Dune: Part Two", "Dune: Çöl Gezegeni Bölüm İki"], year: 2024)
        #expect(picked.map(\.id) == [1, 4]) // "Dunes" kelime olarak eşleşmez; soundtrack sözcüğü öne alır
        #expect(Soundtracks.match(albums, titles: ["Dune"], year: 2021).first?.id == 2)
    }

    @Test func parcalarVeAramalar() {
        let tracks = Soundtracks.tracks(data([
            ["wrapperType": "collection", "collectionId": 1],
            ["wrapperType": "track", "trackId": 12, "trackName": "B", "discNumber": 1, "trackNumber": 2, "previewUrl": "https://p/2.m4a"],
            ["wrapperType": "track", "trackId": 11, "trackName": "A", "discNumber": 1, "trackNumber": 1, "trackTimeMillis": 180000],
        ]))
        #expect(tracks.map(\.name) == ["A", "B"])
        #expect(tracks[1].previewUrl != nil)
        #expect(Soundtracks.queries(title: "Kızılcık Şerbeti", originalTitle: "Kızılcık Şerbeti") == ["Kızılcık Şerbeti soundtrack"])
        #expect(Soundtracks.queries(title: "Parazit", originalTitle: "Parasite") == ["Parasite soundtrack", "Parazit müzikleri"])
        #expect(Soundtracks.normalize("Ocean's Eleven: İstanbul") == "oceans eleven istanbul")
        #expect(Soundtracks.containsWords("dune part two original", "dune part two"))
        #expect(!Soundtracks.containsWords("dunes of arrakis", "dune"))
    }
}
