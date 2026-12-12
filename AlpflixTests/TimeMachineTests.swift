import Foundation
import Testing
@testable import Alpflix

/// Zaman makinesi hesapları (Aşama 7.11; Android `TimeMachineTest` ile aynı).
struct TimeMachineTests {
    @Test func yillarVeOnYillar() {
        #expect(TimeMachine.years(currentYear: 2026) == 1920...2027)
        #expect(TimeMachine.clampYear(1800, currentYear: 2026) == 1920)
        #expect(TimeMachine.clampYear(2100, currentYear: 2026) == 2027)
        let decades = TimeMachine.decades(currentYear: 2026)
        #expect(decades.first?.start == 1920 && decades.first?.year == 1925)
        #expect(decades.last?.start == 2020 && decades.last?.year == 2025)
        #expect(TimeMachine.decades(currentYear: 2022).last?.year == 2022)
    }

    @Test func ayAraligiVeKaristirma() {
        let feb = TimeMachine.monthRange(year: 2024, month: 2)
        #expect(feb.from == "2024-02-01" && feb.to == "2024-02-29")
        #expect(TimeMachine.monthRange(year: 2026, month: 12).to == "2026-12-31")
        #expect(TimeMachine.interleave([1, 2, 3], [10]) == [1, 10, 2, 3])
        #expect(StoryEras.all.allSatisfy { L.storyEraNames[$0.key] != nil })
    }
}
