import Foundation

/// Bölümler arasında ses ve altyazı dili (Aşama 8.2): bir dizide seçilen ses/altyazı dili o dizinin sonraki
/// bölümlerinde kendiliğinden seçilir. Dizi başına tek kayıt; yalnız kullanıcının kendi seçimi yazılır.
struct TrackChoiceMemory: Codable, Equatable {
    /// Ses dilinin anahtarı (`TrackMemory.languageKey`), ör. "tr", "en", "ja".
    var audio: String?
    /// Altyazı dilinin anahtarı; `TrackMemory.off` altyazı kapalı.
    var subtitle: String?
}

enum TrackMemory {
    static let off = "off"

    /// Yaygın dil adları ve ISO 639-2 kodları → iki harfli kod. VLC iz adları "Türkçe - [Turkish]",
    /// "Track 1 - [eng]" ya da "English 5.1" gibi gelir; eklenti altyazıları "tur", "en", "pt-BR".
    private static let aliases: [String: String] = [
        "tr": "tr", "tur": "tr", "turkish": "tr", "türkçe": "tr", "turkce": "tr",
        "en": "en", "eng": "en", "english": "en", "ingilizce": "en", "i̇ngilizce": "en",
        "de": "de", "ger": "de", "deu": "de", "german": "de", "deutsch": "de", "almanca": "de",
        "fr": "fr", "fre": "fr", "fra": "fr", "french": "fr", "français": "fr", "francais": "fr", "fransızca": "fr",
        "es": "es", "spa": "es", "spanish": "es", "español": "es", "espanol": "es", "castilian": "es", "ispanyolca": "es",
        "it": "it", "ita": "it", "italian": "it", "italiano": "it", "italyanca": "it",
        "pt": "pt", "por": "pt", "portuguese": "pt", "português": "pt", "portugues": "pt", "pob": "pt", "portekizce": "pt",
        "ru": "ru", "rus": "ru", "russian": "ru", "русский": "ru", "rusça": "ru",
        "ja": "ja", "jpn": "ja", "japanese": "ja", "日本語": "ja", "japonca": "ja",
        "ko": "ko", "kor": "ko", "korean": "ko", "한국어": "ko", "korece": "ko",
        "zh": "zh", "chi": "zh", "zho": "zh", "chinese": "zh", "mandarin": "zh", "中文": "zh", "çince": "zh",
        "ar": "ar", "ara": "ar", "arabic": "ar", "arapça": "ar",
        "hi": "hi", "hin": "hi", "hindi": "hi",
        "nl": "nl", "dut": "nl", "nld": "nl", "dutch": "nl", "nederlands": "nl",
        "pl": "pl", "pol": "pl", "polish": "pl", "polski": "pl",
        "sv": "sv", "swe": "sv", "swedish": "sv", "svenska": "sv",
        "da": "da", "dan": "da", "danish": "da", "dansk": "da",
        "no": "no", "nor": "no", "nob": "no", "norwegian": "no", "norsk": "no",
        "fi": "fi", "fin": "fi", "finnish": "fi", "suomi": "fi",
        "el": "el", "gre": "el", "ell": "el", "greek": "el", "yunanca": "el",
        "he": "he", "heb": "he", "hebrew": "he",
        "fa": "fa", "per": "fa", "fas": "fa", "persian": "fa", "farsi": "fa",
        "hu": "hu", "hun": "hu", "hungarian": "hu", "magyar": "hu",
        "cs": "cs", "cze": "cs", "ces": "cs", "czech": "cs",
        "ro": "ro", "rum": "ro", "ron": "ro", "romanian": "ro",
        "uk": "uk", "ukr": "uk", "ukrainian": "uk",
        "th": "th", "tha": "th", "thai": "th",
        "id": "id", "ind": "id", "indonesian": "id",
    ]

    /// İz adından ya da dil kodundan dil anahtarı; tanınmazsa nil (o zaman hatırlanmaz).
    static func languageKey(_ text: String?) -> String? {
        guard let text = text?.trimmingCharacters(in: .whitespaces), !text.isEmpty else { return nil }
        let lower = text.lowercased()
        // Köşeli parantezdeki dil ("Track 1 - [English]") önce.
        var candidates: [String] = []
        if let open = lower.lastIndex(of: "["), let close = lower.lastIndex(of: "]"), open < close {
            candidates.append(String(lower[lower.index(after: open)..<close]).trimmingCharacters(in: .whitespaces))
        }
        candidates.append(lower)
        for candidate in candidates {
            if let hit = aliases[candidate] { return hit }
            // "pt-BR", "en_US" gibi bölge ekleri.
            if let base = candidate.split(whereSeparator: { $0 == "-" || $0 == "_" }).first, let hit = aliases[String(base)], candidate.count <= 6 {
                return hit
            }
        }
        // Ad içinde dil sözcüğü ("English 5.1", "Türkçe Dublaj").
        let words = lower.split(whereSeparator: { !$0.isLetter })
        for word in words { if let hit = aliases[String(word)], word.count > 3 { return hit } }
        return nil
    }

    /// Hatırlanacak anahtar: dil tanınırsa dil kodu, tanınmazsa izin tam adı ("name:track 2"; aynı sürümün
    /// bölümlerinde iz adları aynı gelir).
    static func memoryKey(_ name: String) -> String {
        languageKey(name) ?? "name:" + name.trimmingCharacters(in: .whitespaces).lowercased()
    }

    /// Hatırlanan anahtara uyan ilk iz; yoksa nil.
    static func track(for key: String, in tracks: [TrackChoice]) -> TrackChoice? {
        tracks.first { $0.id >= 0 && memoryKey($0.name) == key }
    }

    // MARK: Kayıt (UserDefaults, dizi kimliğiyle)

    static func load(_ tmdbId: Int, _ defaults: UserDefaults = .standard) -> TrackChoiceMemory? {
        all(defaults)[String(tmdbId)]
    }

    static func remember(_ tmdbId: Int, _ defaults: UserDefaults = .standard, change: (inout TrackChoiceMemory) -> Void) {
        var map = all(defaults)
        var entry = map[String(tmdbId)] ?? TrackChoiceMemory()
        change(&entry)
        map[String(tmdbId)] = entry
        if let data = try? JSONEncoder().encode(map) { defaults.set(data, forKey: SettingsKeys.trackMemory) }
    }

    private static func all(_ defaults: UserDefaults) -> [String: TrackChoiceMemory] {
        guard let data = defaults.data(forKey: SettingsKeys.trackMemory),
              let map = try? JSONDecoder().decode([String: TrackChoiceMemory].self, from: data) else { return [:] }
        return map
    }
}
