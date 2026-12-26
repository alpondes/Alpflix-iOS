import Foundation
import Testing
@testable import Alpflix

/// Çift dokunuşla sarma (3.38).
struct DoubleTapSeekTests {
    private let start = Date(timeIntervalSince1970: 1_000)

    @Test func solGeriSagIleri() {
        #expect(DoubleTapSeek.side(x: 100, width: 800) == .left)
        #expect(DoubleTapSeek.side(x: 700, width: 800) == .right)
        var left = DoubleTapSeek()
        #expect(left.tap(.left, at: start) == nil)
        #expect(left.tap(.left, at: start + 0.2) == -10)
        var right = DoubleTapSeek()
        #expect(right.tap(.right, at: start) == nil)
        #expect(right.tap(.right, at: start + 0.2) == 10)
    }

    @Test func yavasYaDaFarkliYanTekDokunustur() {
        var slow = DoubleTapSeek()
        #expect(slow.tap(.right, at: start) == nil)
        #expect(slow.tap(.right, at: start + 0.5) == nil)
        var sides = DoubleTapSeek()
        #expect(sides.tap(.left, at: start) == nil)
        #expect(sides.tap(.right, at: start + 0.1) == nil)
    }

    @Test func artArdaDokunuslarSurer() {
        var taps = DoubleTapSeek()
        #expect(taps.tap(.right, at: start) == nil)
        #expect(taps.tap(.right, at: start + 0.2) == 10)
        #expect(taps.tap(.right, at: start + 0.7) == 10)
        #expect(taps.tap(.right, at: start + 2) == nil)
    }
}
