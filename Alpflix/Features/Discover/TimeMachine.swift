import SwiftUI

/// Zaman makinesi hesapları (Android `TimeMachine` ile aynı; testli).
enum TimeMachine {
    /// TMDB'de anlamlı veri bu yıldan sonra başlar.
    static let firstYear = 1920

    static func years(currentYear: Int) -> ClosedRange<Int> { firstYear...(currentYear + 1) }

    static func clampYear(_ year: Int, currentYear: Int) -> Int { min(max(year, firstYear), currentYear + 1) }

    /// Onlu yıllar ve her birinin varsayılan yılı (on yılın ortası, bugünü geçmez).
    static func decades(currentYear: Int) -> [(start: Int, year: Int)] {
        stride(from: firstYear, through: currentYear, by: 10).map { (start: $0, year: min($0 + 5, currentYear)) }
    }

    /// Ayın ilk ve son günü ("yyyy-MM-dd").
    static func monthRange(year: Int, month: Int) -> (from: String, to: String) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let first = calendar.date(from: DateComponents(year: year, month: month, day: 1))!
        let days = calendar.range(of: .day, in: .month, for: first)?.count ?? 30
        return (String(format: "%04d-%02d-01", year, month), String(format: "%04d-%02d-%02d", year, month, days))
    }

    /// İki listeyi sırayla karıştırır (biri biterse diğeri devam eder).
    static func interleave<T>(_ a: [T], _ b: [T]) -> [T] {
        var out: [T] = []
        for i in 0..<max(a.count, b.count) {
            if i < a.count { out.append(a[i]) }
            if i < b.count { out.append(b[i]) }
        }
        return out
    }
}
