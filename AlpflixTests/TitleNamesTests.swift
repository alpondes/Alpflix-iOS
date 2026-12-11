import Foundation
import Testing
@testable import Alpflix

/// Ad kuralı ve başlık logosu (Android `TitleNamesTest` ile aynı davranış; Aşama 7.5).
struct TitleNamesTests {
    @Test func turkYapimiOzgunAdla() {
        #expect(TitleNames.display(localized: "Kızılcık", original: "Kızılcık Şerbeti", originalLanguage: "tr", english: nil) == "Kızılcık Şerbeti")
        #expect(TitleNames.display(localized: "Yerel", original: " ", originalLanguage: "tr", english: nil) == "Yerel")
    }

    @Test func ingilizceYapimOzgunAdla() {
        #expect(TitleNames.display(localized: "Yüzüklerin Efendisi", original: "The Lord of the Rings", originalLanguage: "en", english: nil) == "The Lord of the Rings")
    }

    @Test func yabanciYapimIngilizceAdla() {
        #expect(TitleNames.display(localized: "Parazit", original: "기생충", originalLanguage: "ko", english: "Parasite") == "Parasite")
        // İngilizce ad yoksa Latin harfli özgün ad.
        #expect(TitleNames.display(localized: "Kâğıt Ev", original: "La casa de papel", originalLanguage: "es", english: nil) == "La casa de papel")
        // İkisi de yoksa TMDB'nin Türkçe adı.
        #expect(TitleNames.display(localized: "Parazit", original: "기생충", originalLanguage: "ko", english: nil) == "Parazit")
        #expect(TitleNames.needsEnglish("ko"))
        #expect(!TitleNames.needsEnglish("tr") && !TitleNames.needsEnglish("en") && !TitleNames.needsEnglish(nil))
    }

    @Test func dilBilinmiyorsaYalnizLatinDisi() {
        #expect(TitleNames.display(localized: "Benim Dizim", original: nil, originalLanguage: nil, english: "My Show") == "Benim Dizim")
        #expect(TitleNames.display(localized: "東京", original: nil, originalLanguage: nil, english: "Tokyo") == "Tokyo")
    }

    @Test func logoSecimi() {
        let logos: [(path: String, language: String?)] = [
            ("/a.svg", "en"), ("/b.png", "ja"), ("/c.png", nil), ("/d.png", "en"), ("/e.png", "tr"),
        ]
        #expect(TitleNames.pickLogo(logos, originalLanguage: "ko") == "/d.png")
        #expect(TitleNames.pickLogo(logos, originalLanguage: "tr") == "/e.png")
        #expect(TitleNames.pickLogo([("/a.svg", "en"), ("/c.png", nil)], originalLanguage: "en") == "/c.png")
        #expect(TitleNames.pickLogo([("/x.png", "xx")], originalLanguage: "en") == "/x.png")
        #expect(TitleNames.pickLogo([("/b.png", "ja")], originalLanguage: "ja") == nil)
    }
}
