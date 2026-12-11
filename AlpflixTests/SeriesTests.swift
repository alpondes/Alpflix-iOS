import Foundation
import Testing
@testable import Alpflix

/// Film serisi: yayın sırası, sıradaki film, izlenen sayısı (Alptrack'teki gibi; Aşama 7.4).
struct SeriesTests {
    private func part(_ id: Int, _ date: String?) -> SeriesPart {
        SeriesPart(ref: MediaRef(tmdbId: id, type: .movie, title: "\(id)"), releaseDate: date)
    }

    @Test func yayinSirasi() {
        let ordered = FilmSeries.releaseOrder([part(3, "2008-05-01"), part(9, nil), part(1, "2001-12-19"), part(2, "2003-12-17")])
        #expect(ordered.map(\.id) == [1, 2, 3, 9])
    }

    @Test func siradakiVeSayilar() {
        let series = FilmSeries(id: 1, name: "Seri", parts: [part(1, "2001-12-19"), part(2, "2003-12-17"), part(3, "2027-06-01"), part(4, nil)])
        let p = series.progress(today: "2026-12-11", isWatched: { $0 == 1 }, isTracked: { $0 == 1 })
        #expect(p.released.map(\.id) == [1, 2])
        #expect(p.watched == 1)
        #expect(p.next?.id == 2)
        #expect(p.untracked.map(\.id) == [2])
        #expect(!p.finished)
    }

    @Test func seriBitti() {
        let series = FilmSeries(id: 1, name: "Seri", parts: [part(1, "2001-12-19"), part(2, "2003-12-17"), part(3, "2030-01-01")])
        let p = series.progress(today: "2026-12-11", isWatched: { $0 != 3 }, isTracked: { _ in true })
        #expect(p.next == nil)
        #expect(p.finished)
        #expect(p.untracked.isEmpty)
        // Çıkış günü bugünse çıkmış sayılır.
        #expect(FilmSeries.isReleased(part(5, "2026-12-11"), today: "2026-12-11"))
        #expect(!FilmSeries.isReleased(part(6, nil), today: "2026-12-11"))
    }

    @Test func ozet() {
        #expect(L.seriesSummary(4, 1, 2) == "Yayın sırasıyla 4 film · 1/2 izlendi")
        #expect(FilmSeries.today(Date(timeIntervalSince1970: 0)).count == 10)
    }
}
