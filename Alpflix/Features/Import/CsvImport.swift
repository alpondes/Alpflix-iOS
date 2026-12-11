import Foundation

/// RFC 4180 CSV: tırnaklı alanlar, alan içinde virgül, çift tırnak ve satır sonu (Android `Csv` ile aynı).
/// Sondaki boş satırlar atılır; ortadakiler (Letterboxd liste ayıracı) boş satır olarak kalır.
enum CSV {
    static func parse(_ content: String) -> [[String]] {
        var text = content
        if text.hasPrefix("\u{FEFF}") { text.removeFirst() }
        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var quoted = false
        let chars = Array(text)
        var i = 0
        func endField() {
            row.append(field)
            field = ""
        }
        func endRow() {
            endField()
            rows.append(row.count == 1 && row[0].isEmpty ? [] : row)
            row = []
        }
        while i < chars.count {
            let c = chars[i]
            if quoted && c == "\"" && i + 1 < chars.count && chars[i + 1] == "\"" {
                field.append("\"")
                i += 1
            } else if c == "\"" {
                quoted.toggle()
            } else if !quoted && c == "," {
                endField()
            } else if !quoted && (c == "\n" || c == "\r" || c == "\r\n") {
                if c == "\r" && i + 1 < chars.count && chars[i + 1] == "\n" { i += 1 }
                endRow()
            } else {
                field.append(c)
            }
            i += 1
        }
        if !field.isEmpty || !row.isEmpty { endRow() }
        while rows.last?.isEmpty == true { rows.removeLast() }
        return rows
    }
}

/// Bir kerelik IMDb ve Letterboxd CSV içe aktarma (Aşama 7.6; Android `ImportParsers` ile aynı). Puan sütunları hiç
/// okunmaz, yalnız sayılır.
enum CSVImportParser {
    struct Result {
        var items: [ImportItem] = []
        var ignoredRatings = 0
        var unreadable = 0
    }

    // MARK: IMDb

    /// IMDb CSV: izleme listesi (watchlist), puanlar (yalnız izlenme tarihi) ve kişisel listeler.
    static func imdb(fileName: String, content: String) -> Result {
        let rows = CSV.parse(content)
        guard let headerRow = rows.first else { return Result(unreadable: 1) }
        let header = headerRow.map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        func col(_ names: String...) -> Int? { names.lazy.compactMap { header.firstIndex(of: $0) }.first }
        guard let constCol = col("const", "tconst") else { return Result(unreadable: 1) }
        let titleCol = col("title", "original title")
        let typeCol = col("title type")
        let yearCol = col("year")
        let createdCol = col("created", "date added")
        let ratedCol = col("date rated")
        let ratingCol = col("your rating")
        let lower = fileName.lowercased()
        let isRatings = ratedCol != nil || lower.contains("rating")
        let listName = isRatings || lower.contains("watchlist") ? nil : listNameFromFile(fileName)
        var result = Result()
        for row in rows.dropFirst() {
            func cell(_ i: Int?) -> String? { i.flatMap { row.indices.contains($0) ? row[$0].trimmingCharacters(in: .whitespaces) : nil } }
            guard let imdb = cell(constCol), imdb.hasPrefix("tt") else { continue }
            if let rating = cell(ratingCol), !rating.isEmpty { result.ignoredRatings += 1 }
            let type: MediaType
            switch cell(typeCol)?.lowercased() ?? "" {
            case "tvseries", "tv series", "tvminiseries", "tv mini series", "tv mini-series": type = .tv
            case "tvepisode", "tv episode": continue
            default: type = .movie
            }
            let kind: ImportKind = isRatings ? .watched : (listName == nil ? .watchlist : .listItem)
            var item = ImportItem(kind: kind, title: cell(titleCol) ?? "", year: cell(yearCol).flatMap { Int($0) }, type: type, imdbId: imdb, tmdbId: nil)
            item.listName = listName
            if isRatings { item.watchedAt = (cell(ratedCol) ?? cell(createdCol)).flatMap(parseDate) }
            result.items.append(item)
        }
        return result
    }

    // MARK: Letterboxd

    /// Letterboxd CSV (yalnız film): diary.csv ve watched.csv izleme, watchlist.csv izleme listesi, lists klasöründeki
    /// dosyalar kişisel liste. ratings.csv ve Rating sütunu yok sayılır.
    static func letterboxd(fileName: String, content: String) -> Result {
        let lower = fileName.lowercased()
        let all = CSV.parse(content)
        guard !all.isEmpty else { return Result(unreadable: 1) }
        if lower.hasSuffix("ratings.csv") || lower.contains("/ratings") {
            return Result(ignoredRatings: max(0, all.count - 1))
        }
        var listName: String?
        var rows = all
        if all.first?.first?.lowercased().hasPrefix("letterboxd list export") == true {
            let named = all.count > 2 && all[2].count > 1 ? all[2][1].trimmingCharacters(in: .whitespaces) : ""
            listName = named.isEmpty ? listNameFromFile(fileName) : named
            if let start = all.firstIndex(where: { $0.first?.trimmingCharacters(in: .whitespaces).lowercased() == "position" }) {
                rows = Array(all[start...])
            } else {
                rows = []
            }
        }
        guard let headerRow = rows.first else { return Result(unreadable: 1) }
        let header = headerRow.map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        guard let nameCol = header.firstIndex(of: "name") else { return Result(unreadable: 1) }
        let yearCol = header.firstIndex(of: "year")
        let dateCol = header.firstIndex(of: "date")
        let watchedDateCol = header.firstIndex(of: "watched date")
        let ratingCol = header.firstIndex(of: "rating")
        let kind: ImportKind = listName != nil ? .listItem : (lower.contains("watchlist") ? .watchlist : .watched)
        var result = Result()
        for row in rows.dropFirst() {
            func cell(_ i: Int?) -> String? { i.flatMap { row.indices.contains($0) ? row[$0].trimmingCharacters(in: .whitespaces) : nil } }
            guard let title = cell(nameCol), !title.isEmpty else { continue }
            if let rating = cell(ratingCol), !rating.isEmpty { result.ignoredRatings += 1 }
            let date = cell(watchedDateCol).flatMap { $0.isEmpty ? nil : $0 } ?? cell(dateCol)
            var item = ImportItem(kind: kind, title: title, year: cell(yearCol).flatMap { Int($0) }, type: .movie, imdbId: nil, tmdbId: nil)
            item.listName = listName
            if kind == .watched { item.watchedAt = date.flatMap(parseDate) }
            result.items.append(item)
        }
        return result
    }

    /// Letterboxd dışa aktarımında diary.csv tarihli izlemeleri, watched.csv ise izlenmiş bütün filmleri içerir:
    /// ikisi birlikte gelirse watched.csv'den yalnız diary'de olmayan filmler alınır (aynı film iki kez sayılmasın).
    static func letterboxdMerged(_ files: [(name: String, content: String)]) -> Result {
        var result = Result()
        var diaryKeys = Set<String>()
        var watched: [ImportItem] = []
        for file in files {
            let base = (file.name as NSString).lastPathComponent.lowercased()
            // Profil, yorumlar, beğeniler ve silinenler içe aktarılmaz.
            if ["profile.csv", "reviews.csv", "comments.csv"].contains(base) || file.name.lowercased().contains("likes/")
                || file.name.lowercased().contains("deleted/") || file.name.lowercased().contains("orphaned/") { continue }
            let parsed = letterboxd(fileName: file.name, content: file.content)
            result.ignoredRatings += parsed.ignoredRatings
            result.unreadable += parsed.unreadable
            if base == "watched.csv" {
                watched += parsed.items
            } else {
                if base == "diary.csv" { parsed.items.forEach { diaryKeys.insert(key($0)) } }
                result.items += parsed.items
            }
        }
        result.items += watched.filter { !diaryKeys.contains(key($0)) }
        return result
    }

    private static func key(_ item: ImportItem) -> String { "\(item.title.lowercased())|\(item.year ?? 0)" }

    // MARK: Yardımcılar

    /// "lists/hafta-sonu.csv" → "hafta sonu".
    static func listNameFromFile(_ fileName: String) -> String {
        let name = ((fileName as NSString).lastPathComponent as NSString).deletingPathExtension
        let cleaned = name.replacingOccurrences(of: "-", with: " ").replacingOccurrences(of: "_", with: " ").trimmingCharacters(in: .whitespaces)
        return cleaned.isEmpty ? fileName : cleaned
    }

    /// "2024-03-15" ya da "2024-03-15 21:30" → yerel saat (saat yoksa 20:00); ISO 8601 de olur.
    static func parseDate(_ text: String) -> Date? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        if let iso = ISO8601DateFormatter().date(from: trimmed) { return iso }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        for format in ["yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd HH:mm", "yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd'T'HH:mm"] {
            f.dateFormat = format
            if let d = f.date(from: trimmed) { return d }
        }
        f.dateFormat = "yyyy-MM-dd"
        guard let day = f.date(from: String(trimmed.prefix(10))) else { return nil }
        return Calendar.current.date(bySettingHour: 20, minute: 0, second: 0, of: day)
    }
}
