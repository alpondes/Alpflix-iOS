import Foundation

/// Widget metinleri (uygulamadaki `L` eklentide derlenmez; aynı Türkçe dil).
enum WL {
    static let tonight = "Bu akşam"
    static let tonightDesc = "Bugün yayınlanan bölümler."
    static let tonightNone = "Bu akşam yeni bölüm yok."
    static let upNext = "Sıradaki bölüm"
    static let upNextDesc = "Yarım kalanlar ve sıradaki bölümler."
    static let upNextNone = "Devam edecek bir şey yok."
    static let countdown = "Geri sayım"
    static let countdownDesc = "Takip ettiğin dizilerin yaklaşan bölümleri."
    static let countdownNone = "Yaklaşan bölüm yok."
    static let openApp = "Görmek için Alpflix'i bir kez aç."
    static let today = "Bugün"
    static let tomorrow = "Yarın"
    static let dayUnit = "gün"
    static func episodes(_ n: Int) -> String { "\(n) bölüm" }
    static func days(_ n: Int) -> String { "\(n) gün" }
    /// Geri sayım satırı: Bugün, Yarın, 5 gün sonra.
    static func when(_ days: Int) -> String {
        switch days {
        case 0: return today
        case 1: return tomorrow
        default: return "\(days) gün sonra"
        }
    }
}
