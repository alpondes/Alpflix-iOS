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
