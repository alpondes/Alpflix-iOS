import Foundation
import Testing
@testable import Alpflix

/// Eklenti uyarıları (Aşama 8.10).
struct AddonHealthTests {
    private func c(_ ms: Int, _ problem: String? = nil) -> AddonCheck {
        AddonCheck(at: Date(timeIntervalSince1970: 0), ms: ms, problem: problem)
    }

    @Test func failingAfterTwoFailures() {
        #expect(AddonHealthRules.status([]) == .unknown)
        #expect(AddonHealthRules.status([c(500)]) == .ok)
        #expect(AddonHealthRules.status([c(500), c(25_000, "zaman aşımı")]) == .ok)
        #expect(AddonHealthRules.status([c(500), c(900, "bağlanılamadı"), c(25_000, "zaman aşımı")]) == .failing(problem: "zaman aşımı"))
        // Bir başarılı yanıt uyarıyı kaldırır.
        #expect(AddonHealthRules.status([c(900, "x"), c(25_000, "y"), c(700)]) == .ok)
    }

    @Test func slowByMedianOfRecentSuccesses() {
        #expect(AddonHealthRules.status([c(9_000), c(12_000), c(11_000)]) == .slow(seconds: 11))
        #expect(AddonHealthRules.status([c(9_000), c(1_000), c(2_000)]) == .ok)
        // Tek yavaş yanıt yetmez.
        #expect(AddonHealthRules.status([c(20_000)]) == .ok)
    }

    @Test func keyHidesAddress() {
        let url = "https://torrentio.strem.fun/realdebrid=GIZLI/manifest.json"
        let key = AddonHealthRules.key(url)
        #expect(key.count == 64)
        #expect(!key.contains("GIZLI"))
        #expect(key == AddonHealthRules.key(url))
    }

    @Test func reportWarnings() {
        #expect(AddonReport(name: "Torrentio", ms: 800, problem: nil).warning == nil)
        #expect(AddonReport(name: "Torrentio", ms: 12_400, problem: nil).warning == L.addonSlowNow("Torrentio", 12))
        #expect(AddonReport(name: "Torrentio", ms: 25_000, problem: "zaman aşımı").warning == L.addonNoResponse("Torrentio", "zaman aşımı"))
    }

    @Test @MainActor func recordsAndKeepsLastTen() throws {
        let defaults = try #require(UserDefaults(suiteName: "addon-health-tests"))
        defaults.removePersistentDomain(forName: "addon-health-tests")
        let health = AddonHealth(defaults: defaults)
        let manifest = try JSONDecoder().decode(AddonManifest.self, from: Data(#"{"id": "x", "name": "X", "version": "1", "resources": ["stream"], "types": ["movie"]}"#.utf8))
        let addon = InstalledAddon(manifestUrl: "https://x.example/key/manifest.json", manifest: manifest, enabled: true)
        for i in 0..<12 { health.record(addon, c(i)) }
        #expect(health.history.values.first?.count == AddonHealthRules.keep)
        #expect(AddonHealth(defaults: defaults).history == health.history)
        health.record(addon, c(1, "a"))
        health.record(addon, c(1, "b"))
        #expect(health.status(addon) == .failing(problem: "b"))
    }
}
