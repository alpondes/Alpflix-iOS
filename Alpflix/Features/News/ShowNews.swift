import Foundation

/// Haberler (3.37, Alptrack'teki gibi): takip edilen dizilerin TMDB durumu bir önceki kontrolle karşılaştırılır —
/// yeni sezon onayı, başlangıç tarihi, iptal, final, geri dönüş; takip edilen kişilerin yeni projeleri. İlk kontrol yalnız
/// temel kayıt (haber yok).
enum NewsKind: String, Codable, CaseIterable {
    case renewed, premiereDate, returning, ended, canceled, newProject
}

struct NewsItem: Codable, Hashable, Identifiable {
    let id: String
    let kind: NewsKind
    let title: String
    let body: String
    let poster: String?
    let createdAt: Date
    /// Dokununca açılacak yer: yapım (`tv:123`, `movie:45`) ya da kişi (`person:7`).
    let target: String
    var read = false
}

/// Dizinin son görülen durumu.
struct ShowSnapshot: Codable, Hashable {
    struct Premiere: Codable, Hashable {
        let season: Int
        let airDate: String
    }

    var status: String?
    var lastSeason: Int
    var nextPremiere: Premiere?
    var checkedAt: Date
}

enum ShowNews {
    static let canceled: Set<String> = ["Canceled", "Cancelled"]

    static func dayString(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// TMDB ayrıntısından anlık durum. Gelecek sezon: başlangıcı ileride olan ilk sezon; yoksa sıradaki bölüm 1. bölümse o.
    static func snapshot(status: String?, seasons: [(number: Int, airDate: String?)], next: (season: Int, episode: Int, airDate: String?)?,
                         now: Date = Date(), calendar: Calendar = .current) -> ShowSnapshot {
        let regular = seasons.filter { $0.number > 0 }
        let today = dayString(now, calendar: calendar)
        let upcoming = regular
            .filter { ($0.airDate ?? "") > today }
            .min { $0.number < $1.number }
        var premiere: ShowSnapshot.Premiere?
        if let upcoming, let date = upcoming.airDate {
            premiere = .init(season: upcoming.number, airDate: date)
        } else if let next, next.episode == 1, let date = next.airDate, date > today {
            premiere = .init(season: next.season, airDate: date)
        }
        return ShowSnapshot(status: status, lastSeason: regular.map(\.number).max() ?? 0, nextPremiere: premiere, checkedAt: now)
    }

    static func longDate(_ iso: String) -> String {
        let parser = DateFormatter()
        parser.locale = Locale(identifier: "en_US_POSIX")
        parser.dateFormat = "yyyy-MM-dd"
        guard let date = parser.date(from: iso) else { return iso }
        let f = DateFormatter()
        f.locale = Locale(identifier: "tr_TR")
        f.dateFormat = "d MMMM yyyy"
        return f.string(from: date)
    }

    /// Önceki ve şimdiki durumdan haberler.
    static func diff(key: String, title: String, poster: String?, previous: ShowSnapshot?, current: ShowSnapshot, now: Date = Date()) -> [NewsItem] {
        guard let previous else { return [] }
        var out: [NewsItem] = []
        func push(_ kind: NewsKind, _ body: String, _ extra: String) {
            out.append(NewsItem(id: "\(key):\(kind.rawValue):\(extra)", kind: kind, title: title, body: body, poster: poster,
                                createdAt: now, target: key))
        }
        if current.lastSeason > previous.lastSeason, previous.lastSeason > 0 {
            let date = current.nextPremiere?.season == current.lastSeason ? current.nextPremiere.map { longDate($0.airDate) } : nil
            push(.renewed, L.newsRenewed(current.lastSeason, date), "S\(current.lastSeason)")
        } else if let p = current.nextPremiere, p != previous.nextPremiere {
            let moved = previous.nextPremiere?.season == p.season
            push(.premiereDate, L.newsPremiere(p.season, longDate(p.airDate), moved: moved), "S\(p.season)-\(p.airDate)")
        }
        if let old = previous.status, let new = current.status, old != new {
            if canceled.contains(new), !canceled.contains(old) {
                push(.canceled, L.newsCanceled, new)
            } else if new == "Ended", !canceled.contains(old) {
                push(.ended, L.newsEnded(current.lastSeason), new)
            } else if new == "Returning Series", old == "Ended" || canceled.contains(old) {
                push(.returning, L.newsReturning, new)
            }
        }
        return out
    }

    /// Kişinin yeni projeleri: bilinen yapım anahtarları dışında kalanlar (ilk kontrolde temel kayıt).
    static func newProjects(personId: Int, personName: String, known: Set<String>?, credits: [(key: String, title: String, poster: String?)],
                            now: Date = Date()) -> [NewsItem] {
        guard let known else { return [] }
        var seen = Set<String>()
        return credits.compactMap { c in
            guard !known.contains(c.key), seen.insert(c.key).inserted else { return nil }
            return NewsItem(id: "person:\(personId):\(c.key)", kind: .newProject, title: personName, body: L.newsNewProject(c.title),
                            poster: c.poster, createdAt: now, target: c.key)
        }
    }

    /// Yeni haberler başa; aynı kimlik ikinci kez eklenmez; en çok [limit].
    static func merge(_ existing: [NewsItem], _ new: [NewsItem], limit: Int = 100) -> [NewsItem] {
        let ids = Set(existing.map(\.id))
        let fresh = new.filter { !ids.contains($0.id) }
        return Array((fresh + existing).prefix(limit))
    }

    /// Kişi yapımlarından proje sayılanlar: oyunculuk (kendisi olarak çıkmalar hariç) ve yönetmen/yaratıcı/senarist; talk show ve haber hariç.
    static func projectCredits(_ credits: TMDBCombinedCredits?) -> [(key: String, title: String, poster: String?)] {
        let crewJobs: Set<String> = ["Director", "Creator", "Writer", "Screenplay"]
        var out: [(key: String, title: String, poster: String?)] = []
        var seen = Set<String>()
        func add(_ c: TMDBPersonCredit) {
            guard let type = c.mediaType, type == "tv" || type == "movie", let title = c.title ?? c.name, !title.isEmpty else { return }
            let key = "\(type):\(c.id)"
            guard seen.insert(key).inserted else { return }
            out.append((key, title, c.posterPath))
        }
        for c in credits?.cast ?? [] {
            let character = (c.character ?? "").lowercased()
            if ["self", "himself", "herself", "kendisi"].contains(where: { character.contains($0) }) { continue }
            add(c)
        }
        for c in credits?.crew ?? [] where crewJobs.contains(c.job ?? "") { add(c) }
        return out
    }
}
