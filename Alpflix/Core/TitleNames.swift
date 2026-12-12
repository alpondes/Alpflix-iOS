import Foundation

/// Gösterilecek yapım adı ve başlık logosu (Android `TitleNames`, kullanıcı kararı): Türk yapımları Türkçe (özgün)
/// adıyla, yabancı yapımlar İngilizce adıyla. İngilizce ad yoksa Latin harfli özgün ad, o da yoksa TMDB'nin Türkçe adı.
/// Özgün dili bilinmeyen kayıtlarda yalnız Latin dışı adlar İngilizceye çevrilir.
enum TitleNames {
    static let turkish = "tr"
    static let english = "en"

    /// İngilizce adın ayrıca istenmesi gereken yapım mı (özgün dili Türkçe ya da İngilizce değil).
    static func needsEnglish(_ originalLanguage: String?) -> Bool {
        guard let language = originalLanguage, !language.isEmpty else { return false }
        return language != turkish && language != english
    }

    static func display(localized: String, original: String?, originalLanguage: String?, english: String?) -> String {
        let originalLatin = usable(original)
        switch originalLanguage ?? "" {
        case "":
            return latinTitle(localized, english: english, original: original)
        case turkish:
            if let original, !original.trimmingCharacters(in: .whitespaces).isEmpty { return original.trimmingCharacters(in: .whitespaces) }
            return localized
        case Self.english:
            return originalLatin ?? usable(english) ?? latinTitle(localized, english: nil, original: original)
        default:
            return usable(english) ?? originalLatin ?? latinTitle(localized, english: nil, original: original)
        }
    }

    /// Başlık logosu (dosya yolu, dil): adla aynı kural. Türk yapımında Türkçe, yabancıda İngilizce logo; yoksa dilsiz;
    /// hiçbiri yoksa nil (ad yazıyla). Yalnız PNG (SVG çizilmez); TMDB'nin sırası korunur.
    static func pickLogo(_ logos: [(path: String, language: String?)], originalLanguage: String?) -> String? {
        let wanted = originalLanguage == turkish ? turkish : english
        let png = logos.filter { $0.path.lowercased().hasSuffix(".png") }
        return png.first { $0.language == wanted }?.path
            ?? png.first { ($0.language ?? "").isEmpty || $0.language == "xx" }?.path
    }

    /// Latin harfli mi (Korece, Japonca, Kiril vb. değil); harf yoksa (yalnız rakam) Latin sayılır.
    static func isLatin(_ text: String) -> Bool {
        text.unicodeScalars.filter { CharacterSet.letters.contains($0) }
            .allSatisfy { $0.value < 0x0250 || (0x1E00...0x1EFF).contains($0.value) }
    }

    private static func usable(_ text: String?) -> String? {
        guard let trimmed = text?.trimmingCharacters(in: .whitespaces), !trimmed.isEmpty, isLatin(trimmed) else { return nil }
        return trimmed
    }

    private static func latinTitle(_ title: String, english: String?, original: String?) -> String {
        if isLatin(title) { return title }
        return usable(english) ?? usable(original) ?? title
    }
}
