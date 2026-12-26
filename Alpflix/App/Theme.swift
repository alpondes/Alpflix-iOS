import SwiftUI

/// Alpflix tasarım sistemi (3.0, kullanıcı kararı: Alptrack'in tasarımı, Alpflix'in turuncusu; Android 8.0 ile aynı):
/// sakin, nötr, neredeyse siyah zemin; rengi afişler verir; ince ışık kenarları; Geist ve Geist Mono. Saf siyah/beyaz yok.
enum Theme {
    /// 3.28 (Cam Katmanlar): zemin hafif soğuk siyah; renk ortam ışıklarından ve afişlerden gelir.
    static let background = Color(red: 0x10 / 255, green: 0x10 / 255, blue: 0x15 / 255)
    /// Ortam ışıkları (`AmbientBackground`): solda mavi-gri, sağda sıcak.
    static let ambientCool = Color(red: 0x2E / 255, green: 0x4A / 255, blue: 0x5E / 255)
    static let ambientWarm = Color(red: 0x5A / 255, green: 0x33 / 255, blue: 0x24 / 255)
    /// Cam yüzeyler: beyaz %8 dolgu, %16 kenar; vurgulu cam %12.
    static let glass = Color.white.opacity(0.08)
    static let glassHigh = Color.white.opacity(0.12)
    static let glassStroke = Color.white.opacity(0.16)
    static let surface = Color(red: 0x13 / 255, green: 0x13 / 255, blue: 0x16 / 255)
    static let surfaceHigh = Color(red: 0x1B / 255, green: 0x1B / 255, blue: 0x1F / 255)
    static let border = Color(red: 0x27 / 255, green: 0x27 / 255, blue: 0x2C / 255)
    static let text = Color(red: 0xED / 255, green: 0xED / 255, blue: 0xEF / 255)
    static let textSecondary = Color(red: 0x9B / 255, green: 0x9B / 255, blue: 0xA4 / 255)
    static let accent = Color(red: 0xF2 / 255, green: 0x78 / 255, blue: 0x4B / 255)
    static let onAccent = Color(red: 0x3A / 255, green: 0x12 / 255, blue: 0x06 / 255)
    static let success = Color(red: 0x3D / 255, green: 0xD6 / 255, blue: 0x8C / 255)

    static let posterRadius: CGFloat = 16
    static let posterWidth: CGFloat = 120
    /// iPad ve geniş ekranda satır afişi.
    static let posterWidthWide: CGFloat = 156
    /// Mac'te satır afişi (kullanıcı isteği: Mac'te kapaklar küçük kalıyordu).
    static let posterWidthMac: CGFloat = 200
    /// İnce ışık kenarı (Alptrack: beyaz %6–8; çizgi değil, kenar gibi okunur).
    static let hairline = Color.white.opacity(0.07)
    /// Mac'te (13 inç) her şey biraz büyük: yazılar, simgeler, boşluklar (uygulama açılışında ayarlanır; widget'ta 1).
    static var scale: CGFloat = 1
    /// Ölçekli değer (sabit simge ve boşluk boyları için).
    static func s(_ value: CGFloat) -> CGFloat { value * scale }
    static var gutter: CGFloat { 16 * scale }
    /// Pano kutuları: sakin yükseltilmiş yüzey ve 18 pt köşe.
    static let tile = Color.white.opacity(0.08)
    static let tileRadius: CGFloat = 20
    /// Büyük cam kartlar (ana sayfadaki "Kaldığın yerden").
    static let heroRadius: CGFloat = 28
    static var tileGap: CGFloat { 10 * scale }

    /// Başlıklar: Geist kalın (sıkı harf aralığı için `.tracking(-0.4)` ile).
    static func title(_ size: CGFloat) -> Font { .custom("Geist", size: size * scale).weight(.bold) }
    /// Gövde: Geist.
    static func body(_ size: CGFloat = 16) -> Font { .custom("Geist", size: size * scale) }
    /// Afiş ve kart altındaki yapım adları (kullanıcı isteği, 3.33): Fraunces SemiBold (OFL, `Resources/Fonts`).
    static func titleSerif(_ size: CGFloat = 15) -> Font { .custom("Fraunces-SemiBold", size: size * scale) }
    /// Sayılar: Geist Mono (süreler, S01B05).
    static func mono(_ size: CGFloat = 13) -> Font { .custom("Geist Mono", size: size * scale) }
    /// Wrapped gibi iri sayılar ve başlıklar: Geist Black.
    static func display(_ size: CGFloat) -> Font { .custom("Geist", size: size * scale).weight(.black) }
}

extension String {
    /// Türkçe büyük harf (i → İ).
    var uppercaseTr: String { uppercased(with: Locale(identifier: "tr_TR")) }

    /// Boşsa yerine konacak metin.
    func ifEmpty(_ fallback: String) -> String { isEmpty ? fallback : self }
}

/// "S01B05" biçimi.
func episodeCode(_ season: Int, _ episode: Int) -> String {
    String(format: "S%02dB%02d", season, episode)
}

/// "1 sa 42 dk" biçimi.
func durationText(minutes: Int) -> String {
    let h = minutes / 60
    let m = minutes % 60
    if h == 0 { return "\(m) dk" }
    return m == 0 ? "\(h) sa" : "\(h) sa \(m) dk"
}

/// "01:23:45" / "23:45" biçimi.
func clockText(ms: Int64) -> String {
    let total = max(0, Int(ms / 1000))
    let h = total / 3600
    let m = (total % 3600) / 60
    let s = total % 60
    return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%02d:%02d", m, s)
}
