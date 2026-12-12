import Foundation
import Testing
@testable import Alpflix

/// İndirme kaynağı seçimi ve sıradaki bölüm.
struct PlaybackTests {
    private func candidate(_ name: String, url: String = "https://debrid.example/f.mkv", group: String? = nil) throws -> StreamCandidate {
        var object: [String: Any] = ["name": name, "url": url]
        if let group { object["behaviorHints"] = ["bingeGroup": group] }
        let stream = try JSONDecoder().decode(AddonStream.self, from: JSONSerialization.data(withJSONObject: object))
        return StreamCandidate(addonName: "Örnek", stream: stream, info: StreamInfo.parse(stream))
    }

    @Test func indirmeKaynagiSecimi() throws {
        let big = try candidate("⚡ 2160p 40 GB")
        let hd = try candidate("⚡ 1080p HEVC 2.1 GB")
        let small = try candidate("⚡ 720p 0.9 GB")
        let torrent = try candidate("1080p 1 GB", url: "magnet:?xt=urn:btih:abc")
        #expect(DownloadPick.choose([big, hd, small, torrent], quality: .balanced, isEpisode: true, group: nil) == hd)
        #expect(DownloadPick.choose([big, hd, small], quality: .small, isEpisode: true, group: nil) == small)
        #expect(DownloadPick.choose([torrent], quality: .best, isEpisode: false, group: nil) == nil)
    }

    @Test func siradakiBolum() throws {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let seasons = try decoder.decode([TMDBSeasonSummary].self, from: Data(#"[{"season_number":0,"episode_count":3},{"season_number":1,"episode_count":3},{"season_number":2,"episode_count":10}]"#.utf8))
        let last = try decoder.decode(TMDBEpisode.self, from: Data(#"{"season_number":2,"episode_number":2}"#.utf8))
        let aired = NextEpisode.aired(seasons: seasons, last: last)
        #expect(aired.count == 5)
        #expect(NextEpisode.target(aired: aired, watched: []) == EpisodeRef(season: 1, episode: 1))
        #expect(NextEpisode.target(aired: aired, watched: [EpisodeRef(season: 1, episode: 3)]) == EpisodeRef(season: 2, episode: 1))
        #expect(NextEpisode.target(aired: aired, watched: Set(aired)) == nil)
    }
}
