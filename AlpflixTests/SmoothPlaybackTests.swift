import Foundation
import Testing
@testable import Alpflix

/// Hız değişiminde ses saati telafisi (3.38).
struct SmoothPlaybackTests {
    /// VLC bir ses bloğunu (taban + gecikme) / hız kadar sonra çalar; hız değişince bu süre aynı kalmalı.
    private func due(_ rate: Float, user: Int) -> Float {
        Float(SmoothPlayback.clockMs + SmoothPlayback.audioDelayMs(user: user, rate: rate)) / rate
    }

    @Test func hizDegisinceSesAyniAndaDevamEder() {
        for user in [0, 150, 1_000] {
            for rate in [Float(1.25), 1.5, 1.75, 2] {
                #expect(abs(due(rate, user: user) - due(1, user: user)) < 1)
            }
        }
    }

    @Test func normalVeYavasHizdaTelafiYok() {
        #expect(SmoothPlayback.audioDelayMs(user: 0, rate: 1) == 0)
        #expect(SmoothPlayback.audioDelayMs(user: 100, rate: 0.5) == 100)
        #expect(SmoothPlayback.audioDelayMs(user: -200, rate: 2) == -200)
    }

    @Test func hizAdimlari() {
        #expect(SmoothPlayback.rates(from: 1, to: 2) == [1.25, 1.5, 1.75, 2])
        #expect(SmoothPlayback.rates(from: 2, to: 1.5) == [1.75, 1.5])
        #expect(SmoothPlayback.rates(from: 1, to: 1).isEmpty)
        #expect(SmoothPlayback.rates(from: 0.75, to: 2).last == 2)
    }
}
