import Foundation
import Testing
@testable import Alpflix

/// Takvim tarih hesapları (Aşama 7.8; Android `CalendarMath` ile aynı: hafta pazartesi başlar).
struct CalendarTests {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()

    private func day(_ y: Int, _ m: Int, _ d: Int) -> Date { calendar.date(from: DateComponents(year: y, month: m, day: d))! }

    @Test func haftaPazartesiBaslar() {
        // 11 Aralık 2026 Cuma.
        let week = CalendarMath.week(day(2026, 12, 11), calendar: calendar)
        #expect(week.first == day(2026, 12, 7))
        #expect(week.last == day(2026, 12, 13))
        #expect(week.count == 7)
        // Pazar, kendi haftasının son günü.
        #expect(CalendarMath.weekStart(day(2026, 12, 13), calendar: calendar) == day(2026, 12, 7))
    }

    @Test func ayIzgarasi() {
        // Aralık 2026: 1'i Salı → başta bir boş hücre; 31 gün → 35 hücre.
        let grid = CalendarMath.monthGrid(day(2026, 12, 15), calendar: calendar)
        #expect(grid.count == 35)
        #expect(grid[0] == nil)
        #expect(grid[1] == day(2026, 12, 1))
        #expect(grid.compactMap { $0 }.count == 31)
        // Şubat 2027: 1'i Pazartesi, 28 gün → tam 4 hafta.
        let feb = CalendarMath.monthGrid(day(2027, 2, 10), calendar: calendar)
        #expect(feb.count == 28)
        #expect(feb.first == day(2027, 2, 1))
    }
}

/// Takvim ajandası (Aşama 8.5).
struct AgendaTests {
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Istanbul")!
        return c
    }

    private func day(_ d: Int, _ h: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: d, hour: h))!
    }

    @Test func groupsOnlyDaysWithItemsInWindow() {
        let dates = [day(10), day(11, 9), day(11, 22), day(13), day(24), day(25), day(30)]
        let groups = CalendarMath.agenda(dates, date: { $0 }, from: day(11, 15), calendar: calendar)
        // 11 Aralık'tan 14 gün: 11–24 dahil, 25 hariç; geçmiş gün yok.
        #expect(groups.map { calendar.component(.day, from: $0.day) } == [11, 13, 24])
        #expect(groups.first?.items.count == 2)
    }

    @Test func emptyWindow() {
        #expect(CalendarMath.agenda([day(1)], date: { $0 }, from: day(11), calendar: calendar).isEmpty)
        #expect(CalendarMath.agenda([Date](), date: { $0 }, from: day(11), calendar: calendar).isEmpty)
    }
}

/// Yeni bölüm bildirimi saati (Aşama 8.11).
struct AlertTimeTests {
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Istanbul")!
        return c
    }

    @Test func componentsUseChosenTime() {
        let air = calendar.date(from: DateComponents(year: 2026, month: 12, day: 18, hour: 3))!
        let c = EpisodeAlerts.components(for: air, minutes: 21 * 60 + 30, calendar: calendar)
        #expect(c.year == 2026 && c.month == 12 && c.day == 18)
        #expect(c.hour == 21 && c.minute == 30)
        let d = EpisodeAlerts.components(for: air, minutes: EpisodeAlerts.defaultMinutes, calendar: calendar)
        #expect(d.hour == 10 && d.minute == 0)
    }

    @Test func clampsAndRoundTrips() {
        #expect(EpisodeAlerts.clamp(-5) == 0)
        #expect(EpisodeAlerts.clamp(5_000) == 23 * 60 + 59)
        let date = EpisodeAlerts.date(minutes: 8 * 60 + 15, calendar: calendar)
        #expect(EpisodeAlerts.minuteOfDay(date, calendar: calendar) == 8 * 60 + 15)
    }
}
