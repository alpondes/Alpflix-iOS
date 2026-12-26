import Foundation

enum MediaType: String, Codable, Hashable {
    case movie
    case tv

    /// Stremio eklentilerindeki tür adı.
    var addonType: String { self == .movie ? "movie" : "series" }
}

/// Uygulamanın her yerinde kullanılan yapım kısa bilgisi (kart, kütüphane, gezinme).
struct MediaRef: Codable, Hashable, Identifiable {
    let tmdbId: Int
    let type: MediaType
    var title: String
    var posterPath: String?
    var backdropPath: String?
    var year: Int?

    var id: String { "\(type.rawValue):\(tmdbId)" }
}

struct TMDBPage<T: Decodable>: Decodable {
    let page: Int?
    let results: [T]
    let totalPages: Int?
}

struct TMDBItem: Codable, Hashable {
    let id: Int
    let mediaType: String?
    let title: String?
    let name: String?
    let posterPath: String?
    let backdropPath: String?
    let releaseDate: String?
    let firstAirDate: String?
    let overview: String?
    /// Ad kuralı için (0.9): yabancı yapım İngilizce adıyla.
    let originalLanguage: String?
    let originalTitle: String?
    let originalName: String?
    /// Karışık listelerde (dönem makinesi) türü bilinmeyen kayıt için; TMDB yanıtında yok.
    var mediaTypeHint: MediaType? = nil
    /// Tür kimlikleri (galaksi kümeleri; 3.9).
    var genreIds: [Int]? = nil

    /// [fallback]: liste uç noktası türü bildirmiyorsa (movie/popular gibi).
    func ref(fallback: MediaType? = nil) -> MediaRef? {
        let type: MediaType
        switch mediaType {
        case "movie": type = .movie
        case "tv": type = .tv
        case nil: guard let f = fallback else { return nil }; type = f
        default: return nil
        }
        let label = (type == .movie ? (title ?? name) : (name ?? title)) ?? ""
        guard !label.isEmpty else { return nil }
        return MediaRef(tmdbId: id, type: type, title: label, posterPath: posterPath, backdropPath: backdropPath, year: yearOf(releaseDate ?? firstAirDate))
    }
}

func yearOf(_ date: String?) -> Int? {
    guard let date, date.count >= 4 else { return nil }
    return Int(date.prefix(4))
}

func dateOf(_ value: String?) -> Date? {
    guard let value, value.count >= 10 else { return nil }
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "yyyy-MM-dd"
    return f.date(from: String(value.prefix(10)))
}

struct TMDBGenre: Codable, Hashable, Identifiable {
    let id: Int
    let name: String
}

struct TMDBGenreList: Decodable {
    let genres: [TMDBGenre]
}

struct TMDBCastMember: Codable, Hashable, Identifiable {
    let id: Int
    let name: String
    let character: String?
    let profilePath: String?
}

struct TMDBCredits: Codable {
    let cast: [TMDBCastMember]?
    var crew: [TMDBCrewMember]? = nil
}

struct TMDBCrewMember: Codable, Hashable {
    let id: Int
    let name: String
    let job: String?
    let profilePath: String?
}

struct TMDBExternalIds: Codable {
    let imdbId: String?
}

struct TMDBSeasonSummary: Codable, Hashable, Identifiable {
    let seasonNumber: Int
    let episodeCount: Int?
    let name: String?
    let posterPath: String?
    let airDate: String?

    var id: Int { seasonNumber }
}

struct TMDBEpisode: Codable, Hashable, Identifiable {
    let seasonNumber: Int
    let episodeNumber: Int
    let name: String?
    let overview: String?
    let stillPath: String?
    let airDate: String?
    let runtime: Int?

    var id: String { "\(seasonNumber)x\(episodeNumber)" }

    var hasAired: Bool {
        guard let date = dateOf(airDate) else { return false }
        return date <= Date()
    }
}

struct TMDBSeason: Codable {
    let seasonNumber: Int?
    let episodes: [TMDBEpisode]
}

struct TMDBDetail: Codable {
    let id: Int
    let title: String?
    let name: String?
    let overview: String?
    let tagline: String?
    let posterPath: String?
    let backdropPath: String?
    let releaseDate: String?
    let firstAirDate: String?
    let runtime: Int?
    let episodeRunTime: [Int]?
    let genres: [TMDBGenre]?
    let seasons: [TMDBSeasonSummary]?
    let credits: TMDBCredits?
    let externalIds: TMDBExternalIds?
    let imdbId: String?
    let lastEpisodeToAir: TMDBEpisode?
    let nextEpisodeToAir: TMDBEpisode?
    let recommendations: TMDBPage<TMDBItem>?
    let status: String?
    let videos: TMDBVideos?
    /// Filmin serisi (TMDB koleksiyonu; 7.4).
    var belongsToCollection: TMDBCollectionRef? = nil
    /// Ad kuralı ve başlık logosu (7.5).
    var originalLanguage: String? = nil
    var originalTitle: String? = nil
    var originalName: String? = nil
    var images: TMDBImageSet? = nil
    /// Dizinin yaratıcıları (Wrapped'te "yaratıcılar"; 3.0).
    var createdBy: [TMDBCrewMember]? = nil
    /// Başarımlar için ülke (3.5): dizide köken ülke, filmde yapım ülkeleri.
    var originCountry: [String]? = nil
    var productionCountries: [TMDBCountry]? = nil
    /// Ödül sezonunda tanınırlık sırası (3.7).
    var voteCount: Int? = nil
    /// Konu etiketleri ("Gerçek hikâyesi"; 3.7): filmde `keywords`, dizide `results`.
    var keywords: TMDBKeywords? = nil

    var keywordNames: [String] { (keywords?.keywords ?? keywords?.results ?? []).map(\.name) }

    /// Ad kuralıyla seçilen PNG logo (Türk yapımında Türkçe, yabancıda İngilizce, yoksa dilsiz).
    var logoPath: String? {
        TitleNames.pickLogo((images?.logos ?? []).map { (path: $0.filePath, language: $0.iso6391) }, originalLanguage: originalLanguage)
    }

    var displayTitle: String { title ?? name ?? "" }
    var imdb: String? { imdbId ?? externalIds?.imdbId }
    var year: Int? { yearOf(releaseDate ?? firstAirDate) }
    var minutes: Int? { runtime ?? episodeRunTime?.first }

    /// Normal sezonlar (özel bölümler, sezon 0, hariç).
    var regularSeasons: [TMDBSeasonSummary] { (seasons ?? []).filter { $0.seasonNumber > 0 } }

    func ref(_ type: MediaType) -> MediaRef {
        MediaRef(tmdbId: id, type: type, title: displayTitle, posterPath: posterPath, backdropPath: backdropPath, year: year)
    }
}

struct TMDBVideos: Codable {
    let results: [TMDBVideo]
}

struct TMDBVideo: Codable, Hashable {
    let key: String
    let site: String?
    let type: String?
    let iso6391: String?
    let official: Bool?
    var name: String? = nil
}

extension TMDBDetail {
    /// Fragman: YouTube, önce Türkçe sonra İngilizce, resmî olanlar önce.
    var trailerURL: URL? {
        trailerKey.flatMap { URL(string: "https://www.youtube.com/watch?v=\($0)") }
    }

    /// Fragmanın YouTube anahtarı (Keşfet önizlemesi de bunu oynatır; 8.6).
    var trailerKey: String? {
        let all = (videos?.results ?? []).filter { $0.site == "YouTube" && ($0.type == "Trailer" || $0.type == "Teaser") }
        let ranked = all.sorted { a, b in
            func score(_ v: TMDBVideo) -> Int {
                (v.type == "Trailer" ? 4 : 0) + (v.iso6391 == "tr" ? 2 : 0) + ((v.official ?? false) ? 1 : 0)
            }
            return score(a) > score(b)
        }
        return ranked.first?.key
    }
}

struct TMDBProvider: Decodable, Hashable, Identifiable {
    let providerId: Int
    let providerName: String
    let logoPath: String?

    var id: Int { providerId }
}

struct TMDBRegionProviders: Decodable {
    let link: String?
    let flatrate: [TMDBProvider]?
    let free: [TMDBProvider]?
    let ads: [TMDBProvider]?
}

struct TMDBProvidersResponse: Decodable {
    let results: [String: TMDBRegionProviders]
}

enum TMDBImage {
    static func poster(_ path: String?, size: String = "w342") -> URL? { url(path, size) }
    static func backdrop(_ path: String?) -> URL? { url(path, "w1280") }
    /// Tam ekran zeminler: Mac'te özgün boy (3.37).
    static func backdropLarge(_ path: String?) -> URL? { url(path, Platform.isMac ? "original" : "w1280") }
    static func still(_ path: String?) -> URL? { url(path, "w300") }
    static func profile(_ path: String?) -> URL? { url(path, "w185") }
    static func logo(_ path: String?) -> URL? { url(path, "w92") }
    static func titleLogo(_ path: String?) -> URL? { url(path, "w500") }

    private static func url(_ path: String?, _ size: String) -> URL? {
        guard let path, !path.isEmpty else { return nil }
        return URL(string: "https://image.tmdb.org/t/p/\(size)\(path)")
    }
}

/// Kişi araması sonucu (3.35; search/person).
struct TMDBPersonHit: Decodable, Hashable, Identifiable {
    let id: Int
    let name: String
    let profilePath: String?
    let knownForDepartment: String?
    let popularity: Double?
}

struct TMDBPerson: Decodable {
    let id: Int
    let name: String
    let biography: String?
    let birthday: String?
    let deathday: String?
    let placeOfBirth: String?
    let profilePath: String?
    let knownForDepartment: String?
    let combinedCredits: TMDBCombinedCredits?
}

struct TMDBCombinedCredits: Decodable {
    let cast: [TMDBPersonCredit]?
    let crew: [TMDBPersonCredit]?
}

/// Kişinin yer aldığı yapım (oyuncu ya da ekip).
struct TMDBPersonCredit: Decodable, Hashable {
    let id: Int
    let mediaType: String?
    let title: String?
    let name: String?
    let posterPath: String?
    let backdropPath: String?
    let releaseDate: String?
    let firstAirDate: String?
    let character: String?
    let job: String?
    let popularity: Double?
    let episodeCount: Int?

    var date: String? { [releaseDate, firstAirDate].compactMap { $0 }.first { !$0.isEmpty } }

    var ref: MediaRef? {
        let type: MediaType
        switch mediaType {
        case "movie": type = .movie
        case "tv": type = .tv
        default: return nil
        }
        let label = (type == .movie ? (title ?? name) : (name ?? title)) ?? ""
        guard !label.isEmpty else { return nil }
        return MediaRef(tmdbId: id, type: type, title: label, posterPath: posterPath, backdropPath: backdropPath, year: yearOf(date))
    }
}

/// Disk önbelleği için (yapım ayrıntısındaki öneriler sayfası).
extension TMDBPage: Encodable where T: Encodable {}

/// Filmin ait olduğu seri (yapım ayrıntısında).
struct TMDBCollectionRef: Codable, Hashable {
    let id: Int
    let name: String
    let posterPath: String?
    let backdropPath: String?
}

/// Serinin filmleri (`collection/{id}`).
struct TMDBCollection: Codable {
    let id: Int
    let name: String
    let parts: [TMDBItem]
}

/// Yapımın görselleri (yalnız logolar kullanılır).
struct TMDBImageSet: Codable, Hashable {
    let logos: [TMDBLogo]?
}

struct TMDBLogo: Codable, Hashable {
    let filePath: String
    /// JSON'da "iso_639_1" (snake_case dönüşümüyle iso6391).
    let iso6391: String?
}

struct TMDBCountry: Codable, Hashable {
    /// JSON'da "iso_3166_1" (snake_case dönüşümüyle iso31661).
    let iso31661: String
}

struct TMDBKeywords: Codable, Hashable {
    struct Keyword: Codable, Hashable {
        let id: Int
        let name: String
    }

    var keywords: [Keyword]? = nil
    var results: [Keyword]? = nil
}
