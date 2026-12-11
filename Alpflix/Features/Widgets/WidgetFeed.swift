import Foundation
import WidgetKit

/// Widget özetini yazar (8.1): ana sayfa takvimi ve "İzlemeye devam et" yüklenince. Bu oturumda henüz
/// yüklenmemiş bölüm, önceki özetten korunur. Değişiklik yoksa widget'lar yeniden yüklenmez.
@MainActor
enum WidgetFeed {
    private static var calendarItems: [WidgetSnapshot.Item]?
    private static var continueItems: [WidgetSnapshot.Item]?
    private static var published: WidgetSnapshot?

    static func update(calendar entries: [CalendarEntry]) {
        // Çevrimdışıyken boş gelen takvim eski özeti silmez.
        guard !entries.isEmpty || NetworkStatus.shared.online else { return }
        calendarItems = entries.map { e in
            WidgetSnapshot.Item(tmdbId: e.ref.tmdbId, type: e.ref.type.rawValue, title: e.ref.title, posterPath: e.ref.posterPath,
                                season: e.season, episode: e.episode, detail: e.name, progress: nil, date: e.date)
        }
        publish()
    }

    static func update(continue items: [ContinueItem]) {
        continueItems = items.prefix(6).map { c in
            WidgetSnapshot.Item(tmdbId: c.ref.tmdbId, type: c.ref.type.rawValue, title: c.ref.title, posterPath: c.ref.posterPath,
                                season: c.season, episode: c.episode, detail: c.subtitle, progress: c.progress, date: nil)
        }
        publish()
    }

    private static func publish() {
        var snapshot = published ?? WidgetShare.read() ?? .empty
        if let calendarItems {
            let split = WidgetSnapshot.split(calendarItems, now: Date(), calendar: .current)
            snapshot.tonight = split.tonight
            snapshot.upcoming = split.upcoming
        }
        if let continueItems { snapshot.upNext = continueItems }
        var compare = snapshot
        compare.updatedAt = published?.updatedAt ?? .distantPast
        guard compare != published else { return }
        snapshot.updatedAt = Date()
        published = snapshot
        guard WidgetShare.write(snapshot) else {
            Log.store.error("Widget özeti yazılamadı")
            return
        }
        WidgetCenter.shared.reloadAllTimelines()
    }
}

/// Widget bağlantısı: alpflix://title/tv/1399 → yapım sayfası.
enum WidgetLink {
    static func parse(_ url: URL) -> (type: MediaType, tmdbId: Int)? {
        guard url.scheme == "alpflix", url.host == "title" else { return nil }
        let parts = url.pathComponents.filter { $0 != "/" }
        guard parts.count == 2, let type = MediaType(rawValue: parts[0]), let id = Int(parts[1]), id > 0 else { return nil }
        return (type, id)
    }
}
