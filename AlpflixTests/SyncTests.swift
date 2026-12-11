import CryptoKit
import Foundation
import Testing
@testable import Alpflix

/// Wi-Fi eşitleme: Android `SyncTest` / `SyncAddonsTest` ile aynı kurallar ve test vektörü.
struct SyncTests {
    @Test func kodAnahtarVeGrup() throws {
        #expect(SyncCrypto.normalize("abcd-efgh-jkmn") == "ABCDEFGHJKMN")
        #expect(SyncCrypto.normalize("ABCD-EFGH-JKM") == nil)
        #expect(SyncCrypto.normalize("ABCD-EFGH-JKM0") == nil)
        let key = SyncCrypto.key("ABCD-EFGH-JKMN")
        #expect(SyncCrypto.group(key) == "9eb1d14e")
        let plain = Data("merhaba".utf8)
        let sealed = try SyncCrypto.seal(plain, key: key)
        #expect(SyncCrypto.open(sealed, key: key) == plain)
        #expect(SyncCrypto.open(sealed, key: SyncCrypto.key("ABCD-EFGH-JKMP")) == nil)
        #expect(SyncCrypto.normalize(SyncCrypto.newCode()) != nil)
    }

    private func doc(_ build: (inout SyncDoc) -> Void) -> SyncDoc {
        var d = SyncDoc(device: "d1", deviceName: "", profile: "Alp")
        build(&d)
        return d
    }

    @Test func birlestirmeKurallari() {
        let now: Int64 = 1_800_000_000_000
        let local = doc { d in
            d.events = [SyncEvent(tmdbId: 1, type: "movie", season: nil, episode: nil, watchedAt: now - 100_000)]
            d.progress = [SyncProgress(tmdbId: 2, type: "tv", season: 1, episode: 1, positionMs: 10, durationMs: 100, updatedAt: now - 50, title: "", poster: nil, year: nil, imdbId: nil)]
        }
        let incoming = doc { d in
            // Aynı izleme 60 sn içinde: tekrar eklenmez; yeni izleme eklenir.
            d.events = [SyncEvent(tmdbId: 1, type: "movie", season: nil, episode: nil, watchedAt: now - 100_000 + 30_000),
                        SyncEvent(tmdbId: 3, type: "movie", season: nil, episode: nil, watchedAt: now - 10)]
            d.progress = [SyncProgress(tmdbId: 2, type: "tv", season: 1, episode: 1, positionMs: 50, durationMs: 100, updatedAt: now, title: "", poster: nil, year: nil, imdbId: nil)]
            d.statuses = [SyncStatus(tmdbId: 4, type: "tv", status: "WATCHING", at: now, title: "X", poster: nil, year: nil, imdbId: nil)]
        }
        let plan = SyncMerge.plan(local: local, incoming: incoming, now: now)
        #expect(plan.eventsToAdd.map(\.tmdbId) == [3])
        #expect(plan.progressToUpsert.map(\.positionMs) == [50])
        #expect(plan.statusesToSet.map(\.tmdbId) == [4])
        #expect(SyncMerge.sameProfile(" alp ", "ALP"))
    }

    @Test func eklentiEsitleme() {
        let now: Int64 = 1_800_000_000_000
        let torrentio = "https://torrentio.example/key=abc/manifest.json"
        let local = [SyncAddon(url: "https://subs.example/manifest.json", at: now - 990)]
        let incoming = [SyncAddon(url: torrentio, at: now - 950), SyncAddon(url: "stremio://subs.example/", at: now - 980)]
        let plan = SyncAddons.plan(local: local, incoming: incoming, now: now)
        #expect(plan.toAdd.map(\.url) == [torrentio])
        #expect(plan.toRemove.isEmpty)
        let installed = [SyncAddon(url: torrentio, at: now - 900)]
        #expect(SyncAddons.plan(local: installed, incoming: [SyncAddon(url: torrentio, at: now - 800, removed: true)], now: now).toRemove.count == 1)
        #expect(SyncAddons.plan(local: installed, incoming: [SyncAddon(url: torrentio, at: now - 950, removed: true)], now: now).toRemove.isEmpty)
        let removedHere = [SyncAddon(url: torrentio, at: now - 700, removed: true)]
        #expect(SyncAddons.plan(local: removedHere, incoming: [SyncAddon(url: torrentio, at: now - 900)], now: now).toAdd.isEmpty)
        #expect(SyncAddons.plan(local: removedHere, incoming: [SyncAddon(url: torrentio, at: now - 600)], now: now).toAdd.count == 1)
    }

    @Test func eskiSurumBelgesiCozulur() throws {
        // addons alanı olmayan (eski sürüm) belge ve bilinmeyen alan sorun çıkarmaz.
        let json = Data(#"{"v":1,"device":"a","profile":"Alp","events":[],"yeniAlan":true}"#.utf8)
        let decoded = try JSONDecoder().decode(SyncDoc.self, from: json)
        #expect(decoded.addons.isEmpty)
        #expect(decoded.profile == "Alp")
    }
}
