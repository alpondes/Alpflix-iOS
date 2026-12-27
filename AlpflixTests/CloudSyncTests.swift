import Foundation
import Testing
@testable import Alpflix

/// iCloud eşitlemesi belgesi (3.40).
struct CloudSyncTests {
    private func doc(events: Int) -> SyncDoc {
        var d = SyncDoc(device: "abc", deviceName: "iPhone", profile: "Alp")
        d.events = (0..<events).map { SyncEvent(tmdbId: 1000 + $0, type: "tv", season: 1, episode: $0 % 20 + 1, watchedAt: Int64(1_700_000_000_000 + $0 * 61_000)) }
        return d
    }

    @Test func gidipGelir() throws {
        let original = doc(events: 50)
        let data = try #require(CloudSyncCodec.encode(original, budget: 450 * 1024))
        let back = try #require(CloudSyncCodec.decode(data))
        #expect(back.profile == "Alp")
        #expect(Set(back.events) == Set(original.events))
    }

    @Test func sigmayincaEnEskiIzlemelerKirpilir() throws {
        let original = doc(events: 20_000)
        let data = try #require(CloudSyncCodec.encode(original, budget: 40 * 1024))
        #expect(data.count <= 40 * 1024)
        let back = try #require(CloudSyncCodec.decode(data))
        #expect(back.events.count < original.events.count)
        // Kalanlar en yeniler.
        let newest = original.events.map(\.watchedAt).max()
        #expect(back.events.map(\.watchedAt).max() == newest)
        #expect(back.events.map(\.watchedAt).min()! > original.events.map(\.watchedAt).min()!)
    }

    @Test func profilOnekiBuyukKucukHarfDuyarsiz() {
        #expect(CloudSyncCodec.prefix(profile: " ALİ ") == CloudSyncCodec.prefix(profile: "ali"))
        #expect(CloudSyncCodec.budget(devices: 1) == CloudSyncCodec.totalBudget / 2)
        #expect(CloudSyncCodec.budget(devices: 3) == CloudSyncCodec.totalBudget / 3)
    }

    @Test func bozukVeriAtlanir() {
        #expect(CloudSyncCodec.decode(Data([1, 2, 3])) == nil)
    }
}
