import Foundation
import Testing
@testable import Alpflix

/// Widget özeti (Aşama 8.1): bu akşam / geri sayım ayrımı, gün farkı, bağlantılar, kodlama.
struct WidgetTests {
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Istanbul")!
        return c
    }

    private func date(_ day: Int, _ hour: Int = 20) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    private func item(_ id: Int, _ day: Int?, hour: Int = 20, season: Int = 1, episode: Int = 1) -> WidgetSnapshot.Item {
        WidgetSnapshot.Item(tmdbId: id, type: "tv", title: "D\(id)", posterPath: "/p\(id).jpg", season: season, episode: episode,
                            detail: nil, progress: nil, date: day.map { date($0, hour) })
    }

    @Test func splitsTonightAndUpcoming() {
        let now = date(11, 9)
        let entries = [item(1, 10), item(2, 11), item(3, 11, hour: 21, episode: 2), item(4, 12), item(4, 13, episode: 2), item(5, 20), item(6, nil)]
        let split = WidgetSnapshot.split(entries, now: now, calendar: calendar)
        #expect(split.tonight.map(\.tmdbId) == [2, 3])
        // Her dizi geri sayımda bir kez, ilk bölümüyle; geçmiş ve tarihsizler yok.
        #expect(split.upcoming.map(\.tmdbId) == [4, 5])
        #expect(split.upcoming.first?.episode == 1)
    }

    @Test func limitsLists() {
        let entries = (1...10).map { item($0, 11) } + (11...20).map { item($0, 12) }
        let split = WidgetSnapshot.split(entries, now: date(11, 9), calendar: calendar, limit: 4)
        #expect(split.tonight.count == 4)
        #expect(split.upcoming.count == 4)
    }

    @Test func daysUntilCountsCalendarDays() {
        let now = date(11, 23)
        #expect(WidgetSnapshot.daysUntil(date(11, 1), from: now, calendar: calendar) == 0)
        #expect(WidgetSnapshot.daysUntil(date(12, 0), from: now, calendar: calendar) == 1)
        #expect(WidgetSnapshot.daysUntil(date(18, 20), from: now, calendar: calendar) == 7)
        #expect(WidgetSnapshot.daysUntil(date(5), from: now, calendar: calendar) == 0)
    }

    @Test func staleSnapshotFiltersByDay() {
        let snapshot = WidgetSnapshot(updatedAt: date(11), tonight: [item(1, 11)], upNext: [], upcoming: [item(2, 12), item(3, 14)])
        // Ertesi gün okununca: dünün "bu akşam"ı düşer, bugünkü bölüm geri sayımda kalır.
        let next = date(12, 8)
        #expect(snapshot.tonight(on: next, calendar: calendar).isEmpty)
        #expect(snapshot.upcoming(after: next, calendar: calendar).map(\.tmdbId) == [2, 3])
        #expect(snapshot.upcoming(after: date(13), calendar: calendar).map(\.tmdbId) == [3])
    }

    @Test func itemCodeAndLinks() throws {
        let i = item(1399, 11, season: 2, episode: 5)
        #expect(i.code == "S02B05")
        #expect(i.url?.absoluteString == "alpflix://title/tv/1399")
        #expect(i.posterURL?.absoluteString == "https://image.tmdb.org/t/p/w185/p1399.jpg")
        let url = try #require(i.url)
        let link = try #require(WidgetLink.parse(url))
        #expect(link.type == .tv && link.tmdbId == 1399)
        #expect(WidgetLink.parse(URL(string: "alpflix://title/movie/27205")!)?.type == .movie)
        #expect(WidgetLink.parse(URL(string: "alpflix://title/book/1")!) == nil)
        #expect(WidgetLink.parse(URL(string: "https://title/tv/1")!) == nil)
        #expect(WidgetLink.parse(URL(string: "alpflix://title/tv/abc")!) == nil)
    }

    @Test func snapshotRoundTrips() throws {
        let snapshot = WidgetSnapshot(updatedAt: Date(timeIntervalSince1970: 1_800_000_000), tonight: [item(1, 11)],
                                      upNext: [WidgetSnapshot.Item(tmdbId: 2, type: "movie", title: "F", posterPath: nil, season: nil,
                                                                   episode: nil, detail: "23 dk kaldı", progress: 0.4, date: nil)],
                                      upcoming: [item(3, 12)])
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        let back = try decoder.decode(WidgetSnapshot.self, from: try encoder.encode(snapshot))
        #expect(back == snapshot)
        #expect(back.upNext.first?.code == nil)
    }
}

/// İndirme Canlı Etkinliği durumu (Aşama 9.1).
struct DownloadSummaryTests {
    private func item(_ id: String, _ state: DownloadState, written: Int64 = 0, total: Int64 = 100, season: Int? = 1, episode: Int? = nil, at: Double = 0) -> DownloadItem {
        DownloadItem(id: id, ref: MediaRef(tmdbId: 1, type: .tv, title: "Dizi", posterPath: nil, backdropPath: nil, year: nil),
                     imdbId: "tt1", season: season, episode: episode ?? Int(id) ?? 1, episodeTitle: nil, sourceName: "x",
                     remoteURL: URL(string: "https://x.example/f")!, fileName: nil, state: state, written: written, total: total,
                     problem: nil, subtitles: [], createdAt: Date(timeIntervalSince1970: at))
    }

    @Test func summarizesBatch() throws {
        let s = try #require(DownloadSummary.state([
            item("1", .done, written: 100), item("2", .running, written: 50, at: 1), item("3", .running, written: 0, at: 2),
        ], wifi: true))
        #expect(s.done == 1 && s.total == 3)
        #expect(abs(s.fraction - 0.5) < 0.0001)
        #expect(s.title == "Dizi · S01B02")
        #expect(!s.finished && !s.waitingWifi)
    }

    @Test func finishedAndWaiting() throws {
        let done = try #require(DownloadSummary.state([item("1", .done, written: 100)], wifi: true))
        #expect(done.finished && done.fraction == 1)
        let waiting = try #require(DownloadSummary.state([item("1", .running, written: 10)], wifi: false))
        #expect(waiting.waitingWifi)
        #expect(DownloadSummary.state([], wifi: true) == nil)
        #expect(DownloadSummary.label(item("1", .running, season: nil)) == "Dizi")
    }
}
