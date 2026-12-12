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
