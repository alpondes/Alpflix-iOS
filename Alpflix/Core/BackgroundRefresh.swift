import BackgroundTasks
import Foundation

/// Arka plan yenilemesi (Aşama 9.3; yedek işi değil): iOS uygun gördüğünde (en erken 6 saatte bir) uygulama
/// açılmadan yeni bölüm bildirimleri yeniden kurulur, hatırlatıcı bildirimleri eşitlenir ve widget özeti tazelenir.
enum BackgroundRefresh {
    static let identifier = "com.alpflix.ios.refresh"
    static let interval: TimeInterval = 6 * 3600

    /// Sıradaki yenilemeyi ister (arka plana geçerken ve her yenilemede). Desteklenmeyen yerde (Mac) sessizce geçer.
    static func schedule() {
        let request = BGAppRefreshTaskRequest(identifier: identifier)
        request.earliestBeginDate = Date().addingTimeInterval(interval)
        do {
            try BGTaskScheduler.shared.submit(request)
        } catch {
            Log.store.info("Arka plan yenilemesi istenemedi")
        }
    }

    @MainActor
    static func run() async {
        schedule()
        guard let store = LibraryStore.current else { return }
        await ReminderScheduler.resync(store.reminderItems)
        let entries = await EpisodeCalendar.load(store)
        if EpisodeAlerts.enabled { await EpisodeAlerts.schedule(entries) }
        WidgetFeed.update(calendar: entries)
    }
}
