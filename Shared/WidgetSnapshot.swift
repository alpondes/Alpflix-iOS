import Foundation

/// Widget'ların okuduğu özet (Aşama 8.1). Uygulama ana sayfayı yenileyince yazar (`WidgetFeed`), widget
/// eklentisi okur. Hem uygulamada hem eklentide derlenir; yalnız Foundation.
struct WidgetSnapshot: Codable, Equatable {
    struct Item: Codable, Equatable, Identifiable {
        let tmdbId: Int
        /// "movie" ya da "tv" (`MediaType.rawValue`).
        let type: String
        let title: String
        let posterPath: String?
        let season: Int?
        let episode: Int?
        /// Bölüm adı ya da "23 dk kaldı" gibi ikinci satır.
        let detail: String?
        /// Yarım kalan için 0...1.
        let progress: Double?
        /// Yayın tarihi (bu akşam ve geri sayım).
        let date: Date?

        var id: String { "\(type):\(tmdbId):\(season ?? 0):\(episode ?? 0)" }

        /// Widget'a dokununca yapım sayfası: alpflix://title/tv/1399
        var url: URL? { URL(string: "alpflix://title/\(type)/\(tmdbId)") }

        /// S01B05 (uygulamadaki `episodeCode` ile aynı biçim).
        var code: String? {
            guard let season, let episode else { return nil }
            return String(format: "S%02dB%02d", season, episode)
        }

        var posterURL: URL? {
            guard let posterPath, !posterPath.isEmpty else { return nil }
            return URL(string: "https://image.tmdb.org/t/p/w185\(posterPath)")
        }
    }

    var updatedAt: Date
    /// Bugün yayınlanan bölümler.
    var tonight: [Item]
    /// İzlemeye devam et: yarım kalanlar ve sıradaki bölümler (son etkinliğe göre).
    var upNext: [Item]
    /// Yarından itibaren yayınlanacak ilk bölümler (geri sayım).
    var upcoming: [Item]

    static let empty = WidgetSnapshot(updatedAt: .distantPast, tonight: [], upNext: [], upcoming: [])

    /// Takvim kayıtlarından bu akşam ve geri sayım listeleri; her dizi geri sayımda bir kez (ilk bölümüyle).
    static func split(_ entries: [Item], now: Date, calendar: Calendar, limit: Int = 6) -> (tonight: [Item], upcoming: [Item]) {
        let today = calendar.startOfDay(for: now)
        let sorted = entries.filter { $0.date != nil }.sorted { $0.date! < $1.date! }
        let tonight = sorted.filter { calendar.isDate($0.date!, inSameDayAs: today) }
        var seen = Set<String>()
        let upcoming = sorted
            .filter { calendar.startOfDay(for: $0.date!) > today }
            .filter { seen.insert("\($0.type):\($0.tmdbId)").inserted }
        return (Array(tonight.prefix(limit)), Array(upcoming.prefix(limit)))
    }

    /// Takvim günü farkı: 0 bugün, 1 yarın; geçmişse 0.
    static func daysUntil(_ date: Date, from now: Date, calendar: Calendar) -> Int {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: date)).day ?? 0
        return max(0, days)
    }

    /// Geri sayımda hâlâ gelecekte olanlar (widget eski özeti gün değişince okursa).
    func upcoming(after now: Date, calendar: Calendar) -> [Item] {
        let today = calendar.startOfDay(for: now)
        return upcoming.filter { ($0.date.map { calendar.startOfDay(for: $0) } ?? today) >= today }
    }

    /// Bu akşam listesi yalnız yazıldığı gün geçerli.
    func tonight(on now: Date, calendar: Calendar) -> [Item] {
        tonight.filter { $0.date.map { calendar.isDate($0, inSameDayAs: now) } ?? false }
    }
}
