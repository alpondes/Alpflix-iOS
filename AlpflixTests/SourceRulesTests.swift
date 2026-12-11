import Foundation
import Testing
@testable import Alpflix

/// Oynatmada kaynak seçim kuralları (Aşama 7.1).
struct SourceRulesTests {
    private func candidate(_ name: String, url: String = "https://debrid.example/f.mkv", group: String? = nil) throws -> StreamCandidate {
        var object: [String: Any] = ["name": name, "url": url]
        if let group { object["behaviorHints"] = ["bingeGroup": group] }
        let stream = try JSONDecoder().decode(AddonStream.self, from: JSONSerialization.data(withJSONObject: object))
        return StreamCandidate(addonName: "Örnek", stream: stream, info: StreamInfo.parse(stream))
    }

    @Test func kurallarSirayla() throws {
        let uhd = try candidate("⚡ 2160p 30 GB")
        let bigHD = try candidate("⚡ 1080p 22 GB")
        let hd = try candidate("⚡ 1080p 8 GB")
        let hdSmall = try candidate("⚡ 1080p 3 GB")
        let uncached = try candidate("1080p 4 GB")
        let all = [uhd, bigHD, hd, hdSmall, uncached]
        // 1080p, hazır, 15 GB altı → uyanların en büyüğü.
        #expect(SourceRules.select(all, rules: SourceRules.defaults) == hd)
        // Kural sırası önemli: önce 4K.
        let uhdFirst = [SourceRule(resolution: 2160, cachedOnly: true)] + SourceRules.defaults
        #expect(SourceRules.select(all, rules: uhdFirst) == uhd)
        // Kapalı kural atlanır.
        var off = uhdFirst
        off[0].enabled = false
        #expect(SourceRules.select(all, rules: off) == hd)
    }

    @Test func uyanYoksaListe() throws {
        let uncached = try candidate("1080p 4 GB")
        let sd = try candidate("⚡ 480p 0.7 GB")
        #expect(SourceRules.select([uncached, sd], rules: SourceRules.defaults) == nil)
        #expect(SourceRules.select([], rules: SourceRules.defaults) == nil)
        // Boş koşullu kural her şeyle eşleşir.
        let any = SourceRule(resolution: nil, cachedOnly: false)
        #expect(SourceRules.select([uncached, sd], rules: [any]) == uncached)
    }

    @Test func torrentSecilmez() throws {
        let torrent = try candidate("⚡ 1080p 2 GB", url: "magnet:?xt=urn:btih:abc")
        #expect(SourceRules.select([torrent], rules: [SourceRule(resolution: nil, cachedOnly: false)]) == nil)
    }

    @Test func ayniSurumOnce() throws {
        let best = try candidate("⚡ 1080p 10 GB", group: "a")
        let same = try candidate("⚡ 720p 1 GB", group: "b")
        #expect(SourceRules.select([best, same], rules: SourceRules.defaults, preferredGroup: "b") == same)
        #expect(SourceRules.select([best, same], rules: SourceRules.defaults, preferredGroup: "yok") == best)
    }

    @Test func kuralKodlama() throws {
        let data = try JSONEncoder().encode(SourceRules.defaults)
        #expect(try JSONDecoder().decode([SourceRule].self, from: data) == SourceRules.defaults)
        #expect(L.sourceRuleSummary(SourceRules.defaults[0]) == "1080p, hazır, 15 GB altı")
    }
}
