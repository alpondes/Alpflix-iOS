import Foundation
import Testing
@testable import Alpflix

/// Haberler (3.37; Alptrack `showNews` ile aynı kurallar).
@MainActor
struct NewsTests {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()
    private var now: Date { calendar.date(from: DateComponents(year: 2026, month: 12, day: 26))! }

    private func snap(_ status: String?, _ last: Int, _ premiere: ShowSnapshot.Premiere? = nil) -> ShowSnapshot {
        ShowSnapshot(status: status, lastSeason: last, nextPremiere: premiere, checkedAt: now)
    }

    @Test func ilkKontrolHaberUretmez() {
        #expect(ShowNews.diff(key: "tv:1", title: "A", poster: nil, previous: nil, current: snap("Returning Series", 3), now: now).isEmpty)
    }

    @Test func yeniSezonOnayi() {
        let cur = snap("Returning Series", 4, .init(season: 4, airDate: "2027-03-01"))
        let news = ShowNews.diff(key: "tv:1", title: "A", poster: nil, previous: snap("Returning Series", 3), current: cur, now: now)
        #expect(news.map(\.kind) == [.renewed])
        #expect(news[0].body.hasPrefix("4. sezon onaylandı!"))
        #expect(news[0].body.contains("Başlangıç"))
    }

    @Test func tarihBelliOldu() {
        let cur = snap("Returning Series", 4, .init(season: 4, airDate: "2027-03-01"))
        let news = ShowNews.diff(key: "tv:1", title: "A", poster: nil, previous: snap("Returning Series", 4), current: cur, now: now)
        #expect(news.map(\.kind) == [.premiereDate])
        #expect(news[0].body.contains("belli oldu"))
    }

    @Test func tarihDegisti() {
        let prev = snap("Returning Series", 4, .init(season: 4, airDate: "2027-03-01"))
        let cur = snap("Returning Series", 4, .init(season: 4, airDate: "2027-04-01"))
        let news = ShowNews.diff(key: "tv:1", title: "A", poster: nil, previous: prev, current: cur, now: now)
        #expect(news.first?.body.contains("değişti") == true)
    }

    @Test func iptalFinalGeriDonus() {
        #expect(ShowNews.diff(key: "tv:1", title: "A", poster: nil, previous: snap("Returning Series", 2), current: snap("Canceled", 2), now: now).map(\.kind) == [.canceled])
        #expect(ShowNews.diff(key: "tv:1", title: "A", poster: nil, previous: snap("Returning Series", 2), current: snap("Ended", 2), now: now).map(\.kind) == [.ended])
        #expect(ShowNews.diff(key: "tv:1", title: "A", poster: nil, previous: snap("Canceled", 2), current: snap("Ended", 2), now: now).isEmpty)
        #expect(ShowNews.diff(key: "tv:1", title: "A", poster: nil, previous: snap("Ended", 2), current: snap("Returning Series", 2), now: now).map(\.kind) == [.returning])
    }

    @Test func gelecekSezonAnlikDurumdan() {
        let s = ShowNews.snapshot(status: "Returning Series", seasons: [(0, nil), (1, "2020-01-01"), (2, "2027-02-02")], next: nil, now: now, calendar: calendar)
        #expect(s.lastSeason == 2)
        #expect(s.nextPremiere == .init(season: 2, airDate: "2027-02-02"))
        let t = ShowNews.snapshot(status: "Returning Series", seasons: [(1, "2020-01-01")], next: (2, 1, "2027-01-10"), now: now, calendar: calendar)
        #expect(t.nextPremiere == .init(season: 2, airDate: "2027-01-10"))
        let u = ShowNews.snapshot(status: "Returning Series", seasons: [(1, "2020-01-01")], next: (1, 5, "2027-01-10"), now: now, calendar: calendar)
        #expect(u.nextPremiere == nil)
    }

    @Test func kisininYeniProjesi() {
        let credits = [(key: "movie:1", title: "Eski", poster: nil as String?), (key: "tv:2", title: "Yeni", poster: nil)]
        #expect(ShowNews.newProjects(personId: 7, personName: "K", known: nil, credits: credits, now: now).isEmpty)
        let news = ShowNews.newProjects(personId: 7, personName: "K", known: ["movie:1"], credits: credits, now: now)
        #expect(news.map(\.target) == ["tv:2"])
        #expect(news[0].kind == .newProject)
    }

    @Test func birlestirmeTekrarsizVeSinirli() {
        let a = NewsItem(id: "a", kind: .canceled, title: "", body: "", poster: nil, createdAt: now, target: "tv:1")
        let b = NewsItem(id: "b", kind: .ended, title: "", body: "", poster: nil, createdAt: now, target: "tv:2")
        let merged = ShowNews.merge([a], [b, a])
        #expect(merged.map(\.id) == ["b", "a"])
        #expect(ShowNews.merge([a], [b], limit: 1).map(\.id) == ["b"])
    }
}
