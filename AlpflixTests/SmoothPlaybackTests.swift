import Foundation
import Testing
@testable import Alpflix

/// Hız değişiminde ses saati telafisi (3.38).
struct SmoothPlaybackTests {
    /// VLC bir ses bloğunu (taban + gecikme) / hız kadar sonra çalar; hız değişince bu süre aynı kalmalı.
    private func due(_ rate: Float, user: Int) -> Float {
        Float(400 + SmoothPlayback.audioDelayMs(user: user, rate: rate, lead: 400)) / rate
    }

    @Test func hizDegisinceSesAyniAndaDevamEder() {
        for user in [0, 150, 1_000] {
            for rate in [Float(1.25), 1.5, 1.75, 2] {
                #expect(abs(due(rate, user: user) - due(1, user: user)) < 1)
            }
        }
    }

    @Test func normalVeYavasHizdaTelafiYok() {
        #expect(SmoothPlayback.audioDelayMs(user: 0, rate: 1, lead: 400) == 0)
        #expect(SmoothPlayback.audioDelayMs(user: 100, rate: 0.5, lead: 400) == 100)
        #expect(SmoothPlayback.audioDelayMs(user: -200, rate: 2, lead: 400) == -200)
    }

    @Test func hizAdimlari() {
        #expect(SmoothPlayback.rates(from: 1, to: 2) == [1.25, 1.5, 1.75, 2])
        #expect(SmoothPlayback.rates(from: 2, to: 1.5) == [1.75, 1.5])
        #expect(SmoothPlayback.rates(from: 1, to: 1).isEmpty)
        #expect(SmoothPlayback.rates(from: 0.75, to: 2).last == 2)
    }

    @Test func vlcBildirimleri() {
        #expect(SyncMessage.parse("playback way too late (135074): flushing buffers") == .drift(135))
        #expect(SyncMessage.parse("playback way too early (-129892): playing silence") == .drift(-129))
        #expect(SyncMessage.parse("playback too late (61000): up-sampling") == .drift(61))
        #expect(SyncMessage.parse("ES_OUT_SET_(GROUP_)PCR  is called too late (pts_delay increased to 424 ms)") == .delay(424))
        #expect(SyncMessage.parse("ES_OUT_SET_(GROUP_)PCR  is called too late (jitter of 90 ms ignored)") == nil)
    }

    @Test func sesPayiKaymadanOgrenilir() {
        var lead = AudioLead()
        #expect(lead.ms == 400)
        // 2x'e geçerken 135 ms geç: gerçek pay daha büyük. Dönüşte erken kalması da aynı yönü gösterir.
        lead.learn(driftMs: 135, from: 1, to: 2, used: 400)
        #expect(lead.ms > 550 && lead.ms < 670)
        var back = AudioLead()
        back.learn(driftMs: -135, from: 2, to: 1, used: 400)
        #expect(back == lead)
        // Art arda ölçümler gerçek paya yaklaşır.
        var guess = AudioLead()
        for _ in 0..<5 { guess.learn(driftMs: (600 - guess.ms) / 2, from: 1, to: 2, used: guess.ms) }
        #expect(abs(guess.ms - 600) < 10)
        guess.learn(driftMs: 5_000, from: 1, to: 2, used: guess.ms)
        #expect(guess.extraMs == 500)
    }
}
