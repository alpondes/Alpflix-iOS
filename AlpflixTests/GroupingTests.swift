import Foundation
import Testing
@testable import Alpflix

/// Kaynak sürüm grupları ve gruplu arama (Aşama 8.9).
struct GroupingTests {
    private func candidate(_ name: String, url: String? = "https://debrid.example/f.mkv", hash: String? = nil) throws -> StreamCandidate {
        var object: [String: Any] = ["name": name]
        if let url { object["url"] = url }
        if let hash { object["infoHash"] = hash }
        let stream = try JSONDecoder().decode(AddonStream.self, from: JSONSerialization.data(withJSONObject: object))
        return StreamCandidate(addonName: "Örnek", stream: stream, info: StreamInfo.parse(stream))
    }

    @Test func groupsByVersionKeepingOrder() throws {
        let a = try candidate("⚡ 2160p DV HDR REMUX 60 GB", url: "https://x/a")
        let b = try candidate("⚡ 1080p x265 4 GB", url: "https://x/b")
        let c = try candidate("⚡ 2160p DV HDR REMUX Atmos 58 GB", url: "https://x/c")
        let d = try candidate("1080p 2 GB", url: "https://x/d")
        let t = try candidate("2160p 40 GB", url: nil, hash: "abc")
        let groups = SourceGroups.make([t, a, b, c, d])
        #expect(groups.map(\.title) == ["4K · DV · HDR · REMUX", "1080p · HEVC", "1080p", L.sourcesTorrentGroup])
        #expect(groups[0].items == [a, c])
        #expect(groups.last?.items == [t])
    }

    /// Çözünürlük süzgeci (3.32): Hepsi önce, sonra 4K/1080p/720p/diğer, yalnız kaynağı olan dilimler; yalnız torrent diğerlerinde.
    @Test func resolutionBuckets() throws {
        let a = try candidate("2160p 40 GB", url: "https://x/a")
        let b = try candidate("1080p 4 GB", url: "https://x/b")
        let c = try candidate("1080p 2 GB", url: "https://x/c")
        let t = try candidate("1080p 3 GB", url: nil, hash: "abc")
        let items = [a, b, c, t]
        let buckets = ResolutionBuckets.make(items)
        #expect(buckets.map(\.resolution) == [nil, 2160, 1080, 0])
        #expect(buckets.map(\.count) == [4, 1, 2, 1])
        #expect(ResolutionBuckets.filter(items, 1080) == [b, c])
        #expect(ResolutionBuckets.filter(items, 0) == [t])
        #expect(ResolutionBuckets.filter(items, nil) == items)
    }

    @Test func versionTitle() throws {
        #expect(SourceGroups.versionTitle(try candidate("720p AV1").info) == "720p · AV1")
        #expect(SourceGroups.versionTitle(try candidate("film").info) == "?")
    }

    @Test func searchGroupsFollowFirstResult() {
        func ref(_ id: Int, _ type: MediaType) -> MediaRef { MediaRef(tmdbId: id, type: type, title: "\(id)", posterPath: nil, backdropPath: nil, year: nil) }
        let groups = SearchGroups.make([ref(1, .tv), ref(2, .movie), ref(3, .tv)])
        #expect(groups.map(\.type) == [.tv, .movie])
        #expect(groups[0].items.map(\.tmdbId) == [1, 3])
        #expect(SearchGroups.make([ref(4, .movie)]).map(\.type) == [.movie])
        #expect(SearchGroups.make([]).isEmpty)
    }
}
