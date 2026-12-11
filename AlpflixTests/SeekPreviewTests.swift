import Foundation
import Testing
@testable import Alpflix

/// Sarma önizlemesi: kaynak türü ve 5 sn'lik dilimler (Aşama 7.3).
struct SeekPreviewTests {
    @Test func kaynakTuru() {
        let local = URL(fileURLWithPath: "/tmp/Downloads/dizi.mkv")
        #expect(SeekPreviewPlan.source(url: local, filename: nil) == .vlc)
        #expect(SeekPreviewPlan.source(url: URL(fileURLWithPath: "/tmp/film.mp4"), filename: nil) == .avFoundation)
        #expect(SeekPreviewPlan.source(url: URL(string: "https://debrid.example/d/abc")!, filename: "Film.2024.1080p.mp4") == .avFoundation)
        #expect(SeekPreviewPlan.source(url: URL(string: "https://debrid.example/f.mkv")!, filename: nil) == .none)
        #expect(SeekPreviewPlan.source(url: URL(string: "https://cdn.example/master.m3u8")!, filename: nil) == .none)
    }

    @Test func dilimler() {
        #expect(SeekPreviewPlan.bucket(0) == 0)
        #expect(SeekPreviewPlan.bucket(4_999) == 0)
        #expect(SeekPreviewPlan.bucket(5_000) == 1)
        #expect(SeekPreviewPlan.bucket(-20) == 0)
        #expect(SeekPreviewPlan.bucketStartMs(SeekPreviewPlan.bucket(62_300)) == 60_000)
    }
}
