import CoreGraphics
import Testing
@testable import Alpflix

/// Görüntü ölçeği (Aşama 8.3).
struct VideoScaleTests {
    private let wide = CGSize(width: 1920, height: 800)     // 2.40:1 film
    private let phone = CGSize(width: 852, height: 393)      // yatay iPhone

    @Test func fitKeepsVLCDefault() {
        #expect(VideoScale.fit.factors(video: wide, view: phone) == CGSize(width: 1, height: 1))
    }

    @Test func fillCoversScreenKeepingAspect() {
        let f = VideoScale.fill.factors(video: wide, view: phone)
        #expect(f.width == f.height)
        // Sığdırınca 852 x 355; doldurmak için 393 / 355.
        #expect(abs(f.height - 393.0 / 355.0) < 0.001)
    }

    @Test func stretchCoversBothAxes() {
        let s = VideoScale.stretch.factors(video: wide, view: phone)
        #expect(abs(s.width - 1) < 0.0001)
        #expect(abs(s.height - 393.0 / 355.0) < 0.001)
        // Dikey video yatay ekranda: yalnız genişlik uzar.
        let tall = VideoScale.stretch.factors(video: CGSize(width: 1080, height: 1920), view: phone)
        #expect(abs(tall.height - 1) < 0.0001)
        #expect(tall.width > 1)
    }

    @Test func unknownSizeIsNeutral() {
        #expect(VideoScale.fill.factors(video: .zero, view: phone) == CGSize(width: 1, height: 1))
        #expect(VideoScale.stretch.factors(video: wide, view: .zero) == CGSize(width: 1, height: 1))
    }
}
