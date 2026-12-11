import Foundation
import Testing
@testable import Alpflix

/// Arka plan yenilemesinde hatırlatıcı bildirimlerinin eşitlenmesi (Aşama 9.3).
struct BackgroundRefreshTests {
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Istanbul")!
        return c
    }

    private func reminder(_ id: Int, day: Int, season: Int? = nil, episode: Int? = nil) -> Reminder {
        Reminder(ref: MediaRef(tmdbId: id, type: season == nil ? .movie : .tv, title: "\(id)", posterPath: nil, backdropPath: nil, year: nil),
                 date: calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: 0))!,
                 kind: "movie", platform: nil, season: season, episode: episode)
    }

    @Test func addsMissingAndRemovesStale() {
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 11, hour: 15))!
        let past = reminder(1, day: 5)
        let today = reminder(2, day: 11)
        let future = reminder(3, day: 20, season: 2, episode: 1)
        let pending = ["movie:2", "movie:99", "ep:tv:5:1:1", "tv:3:s2:e1"]
        let plan = ReminderScheduler.plan([past, today, future], pending: pending, now: now, calendar: calendar)
        // Bugünkü ve gelecekteki kurulu; geçmiş eklenmez; silinen hatırlatıcının bildirimi kalkar, bölüm bildirimi dokunulmaz.
        #expect(plan.add.isEmpty)
        #expect(plan.remove == ["movie:99"])
        let fresh = ReminderScheduler.plan([past, today, future], pending: [], now: now, calendar: calendar)
        #expect(fresh.add.map(\.id) == ["movie:2", "tv:3:s2:e1"])
    }
}
