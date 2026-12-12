import Foundation
import Testing
@testable import Alpflix

/// Bölümler arasında ses ve altyazı dili (Aşama 8.2).
struct TrackMemoryTests {
    @Test func languageFromVLCTrackNames() {
        #expect(TrackMemory.languageKey("Track 1 - [English]") == "en")
        #expect(TrackMemory.languageKey("Türkçe - [Turkish]") == "tr")
        #expect(TrackMemory.languageKey("Dublaj - [tur]") == "tr")
        #expect(TrackMemory.languageKey("English 5.1") == "en")
        #expect(TrackMemory.languageKey("Japanese - [日本語]") == "ja")
        #expect(TrackMemory.languageKey("Track 2") == nil)
        #expect(TrackMemory.languageKey("Disable") == nil)
        #expect(TrackMemory.languageKey(nil) == nil)
    }

    @Test func languageFromAddonCodes() {
        #expect(TrackMemory.languageKey("tur") == "tr")
        #expect(TrackMemory.languageKey("eng") == "en")
        #expect(TrackMemory.languageKey("pt-BR") == "pt")
        #expect(TrackMemory.languageKey("pob") == "pt")
        #expect(TrackMemory.languageKey("en_US") == "en")
        #expect(TrackMemory.languageKey("xx") == nil)
    }

    @Test func memoryKeyFallsBackToName() {
        #expect(TrackMemory.memoryKey("Track 1 - [eng]") == "en")
        #expect(TrackMemory.memoryKey(" Track 2 ") == "name:track 2")
    }

    @Test func findsTrackForKey() {
        let tracks = [TrackChoice(id: -1, name: "Disable"), TrackChoice(id: 1, name: "Track 1 - [English]"),
                      TrackChoice(id: 2, name: "Türkçe - [Turkish]"), TrackChoice(id: 3, name: "Track 3")]
        #expect(TrackMemory.track(for: "tr", in: tracks)?.id == 2)
        #expect(TrackMemory.track(for: "en", in: tracks)?.id == 1)
        #expect(TrackMemory.track(for: "name:track 3", in: tracks)?.id == 3)
        #expect(TrackMemory.track(for: "ja", in: tracks) == nil)
    }

    @Test func remembersPerSeries() throws {
        let defaults = try #require(UserDefaults(suiteName: "track-memory-tests"))
        defaults.removePersistentDomain(forName: "track-memory-tests")
        #expect(TrackMemory.load(1399, defaults) == nil)
        TrackMemory.remember(1399, defaults) { $0.audio = "ja" }
        TrackMemory.remember(1399, defaults) { $0.subtitle = TrackMemory.off }
        TrackMemory.remember(66732, defaults) { $0.subtitle = "tr" }
        #expect(TrackMemory.load(1399, defaults) == TrackChoiceMemory(audio: "ja", subtitle: "off"))
        #expect(TrackMemory.load(66732, defaults) == TrackChoiceMemory(audio: nil, subtitle: "tr"))
    }
}
