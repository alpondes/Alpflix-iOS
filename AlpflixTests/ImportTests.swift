import Foundation
import Testing
@testable import Alpflix

/// Android yedeği, ZIP okuyucu ve Trakt ayrıştırıcısı.
struct ImportTests {
    @Test func androidYedegiOkunur() throws {
        let json = Data("""
        {"schemaVersion":3,"data":{
          "trackedTitles":[{"tmdbId":1399,"mediaType":"tv","imdbId":"tt0944947","displayTitle":"Game of Thrones","year":2011,"status":"WATCHING","addedAt":1700000000000},
                           {"tmdbId":5,"mediaType":"kitap","displayTitle":"Yok","addedAt":0}],
          "watchEvents":[{"tmdbId":1399,"mediaType":"tv","season":1,"episode":1,"watchedAt":1700000100000}],
          "playbackProgress":[{"tmdbId":1399,"mediaType":"tv","season":1,"episode":2,"positionMs":60000,"durationMs":3600000,"updatedAt":1700000200000}],
          "addons":[{"manifestUrl":"https://example.org/manifest.json","manifestJson":"{\\"id\\":\\"x\\",\\"name\\":\\"Örnek\\",\\"version\\":\\"1.0\\",\\"resources\\":[\\"stream\\"],\\"types\\":[\\"movie\\"]}","enabled":true},
                    {"manifestUrl":"https://bozuk.org/manifest.json","manifestJson":"bozuk","enabled":true}]
        }}
        """.utf8)
        let data = try AndroidBackup.parse(json)
        #expect(data.titles.count == 1)
        #expect(data.titles["tv:1399"]?.status == .WATCHING)
        #expect(data.events.count == 1)
        #expect(data.progress.values.first?.ref.title == "Game of Thrones")
        #expect(data.addons.map(\.manifestUrl) == ["https://example.org/manifest.json"])
        #expect(throws: (any Error).self) { try AndroidBackup.parse(Data("bozuk".utf8)) }
    }

    /// Saklanmış (sıkıştırmasız) girdilerle küçük bir ZIP arşivi.
    private func storedZip(_ files: [(String, Data)]) -> Data {
        func le16(_ v: Int) -> [UInt8] { [UInt8(v & 0xff), UInt8((v >> 8) & 0xff)] }
        func le32(_ v: Int) -> [UInt8] { (0..<4).map { UInt8((v >> ($0 * 8)) & 0xff) } }
        var out: [UInt8] = []
        var central: [UInt8] = []
        for (name, content) in files {
            let nameBytes = Array(name.utf8)
            let offset = out.count
            out += le32(0x04034b50) + le16(20) + le16(0) + le16(0) + le16(0) + le16(0) + le32(0)
            out += le32(content.count) + le32(content.count) + le16(nameBytes.count) + le16(0) + nameBytes + Array(content)
            central += le32(0x02014b50) + le16(20) + le16(20) + le16(0) + le16(0) + le16(0) + le16(0) + le32(0)
            central += le32(content.count) + le32(content.count) + le16(nameBytes.count) + le16(0) + le16(0)
            central += le16(0) + le16(0) + le32(0) + le32(offset) + nameBytes
        }
        let centralOffset = out.count
        out += central
        out += le32(0x06054b50) + le16(0) + le16(0) + le16(files.count) + le16(files.count)
        out += le32(central.count) + le32(centralOffset) + le16(0)
        return Data(out)
    }

    @Test func zipOkuyucu() {
        let zip = storedZip([("trakt/watched-history.json", Data("[]".utf8)), ("notlar.txt", Data("x".utf8)), ("trakt/", Data())])
        #expect(ZipReader.isZip(zip))
        let files = ZipReader.files(zip)
        #expect(files.map(\.name) == ["watched-history.json"])
        #expect(ZipReader.files(Data("PK değil".utf8)).isEmpty)
    }

    @Test func traktAyristirici() {
        let history = Data("""
        [{"watched_at":"2024-05-01T20:00:00.000Z","type":"movie","movie":{"title":"Dune","year":2021,"ids":{"tmdb":438631,"imdb":"tt1160419"}}},
         {"watched_at":"2024-05-02T20:00:00.000Z","type":"episode","show":{"title":"Dark","year":2017,"ids":{"tmdb":70523}},"episode":{"season":1,"number":2}}]
        """.utf8)
        let parsed = TraktParser.parse(fileName: "watched-history.json", data: history)
        #expect(parsed.items.count == 2)
        #expect(parsed.items.first?.tmdbId == 438631)
        #expect(parsed.items.last?.season == 1)
        #expect(parsed.items.last?.episode == 2)
        // Puan dosyaları okunmaz, yalnız sayılır.
        let ratings = TraktParser.parse(fileName: "ratings-movies.json", data: Data("[{},{}]".utf8))
        #expect(ratings.items.isEmpty)
        #expect(ratings.ratings == 2)
    }
}
