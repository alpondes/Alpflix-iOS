import Foundation
import os

/// Wikidata sorguları ve Vikipedi özetleri (içerik CC BY-SA; ekranda kaynak gösterilir). Hata ya da ağ yoksa nil.
enum WikiClient {
    /// Wikidata sorgu hizmeti tanımlayıcı bir User-Agent ister.
    private static let userAgent = "Alpflix/3 (personal iOS app; https://github.com/alpondes/Alpflix-iOS)"

    /// SPARQL JSON cevabı (POST: uzun sorgular adres sınırına takılmasın).
    static func sparql(_ query: String, timeout: TimeInterval = 90) async -> Data? {
        var request = URLRequest(url: Awards.endpoint, timeoutInterval: timeout)
        request.httpMethod = "POST"
        request.setValue("application/sparql-results+json", forHTTPHeaderField: "Accept")
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.httpBody = "query=\(ExternalPlayer.encode(query))&format=json".data(using: .utf8)
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return data
    }

    struct Summary: Hashable {
        let text: String
        let url: URL?
        let lang: String
        let thumbnail: URL?
    }

    static func summary(lang: String, title: String) async -> Summary? {
        let path = title.replacingOccurrences(of: " ", with: "_").addingPercentEncoding(withAllowedCharacters: .urlPathAllowed.subtracting(CharacterSet(charactersIn: "/"))) ?? title
        guard let url = URL(string: "https://\(lang).wikipedia.org/api/rest_v1/page/summary/\(path)") else { return nil }
        var request = URLRequest(url: url, timeoutInterval: 20)
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        guard let (data, _) = try? await URLSession.shared.data(for: request),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let extract = obj["extract"] as? String, !extract.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
        let page = ((obj["content_urls"] as? [String: Any])?["mobile"] as? [String: Any])?["page"] as? String
        let thumb = (obj["thumbnail"] as? [String: Any])?["source"] as? String
        return Summary(text: extract, url: page.flatMap(URL.init(string:)), lang: lang, thumbnail: thumb.flatMap(URL.init(string:)))
    }
}

/// Ödül arşivi deposu (Android `AwardsRepository`): kurumlar Wikidata'dan iki adımda alınır, `Application Support/awards`
/// altında saklanır; haftada bir, sezonu süren kurumlar günde bir tazelenir.
@MainActor
@Observable
final class AwardsStore {
    static let shared = AwardsStore()

    private(set) var records: [AwardRecord] = []
    private(set) var running = false
    private(set) var failed: [AwardBody] = []
    private(set) var fetchedAt: [AwardBody: Date] = [:]

    private struct Stored: Codable {
        var fetchedAt: [String: Date] = [:]
        var records: [AwardRecord] = []
    }

    @ObservationIgnored private var loaded = false
    @ObservationIgnored private var task: Task<Void, Never>?

    private static let file: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("awards", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("awards.json")
    }()

    /// Kayıtlı arşivi yükler, eskiyen kurumları arka planda tazeler.
    func start(force: Bool = false) {
        guard task == nil else { return }
        task = Task {
            await refresh(force: force)
            task = nil
        }
    }

    private func refresh(force: Bool) async {
        if !loaded {
            if let data = try? Data(contentsOf: Self.file), let stored = try? JSONDecoder().decode(Stored.self, from: data) {
                records = stored.records
                fetchedAt = Dictionary(uniqueKeysWithValues: stored.fetchedAt.compactMap { k, v in AwardBody(rawValue: k).map { ($0, v) } })
            }
            loaded = true
        }
        let now = Date()
        let c = Calendar.current.dateComponents([.year, .month, .day], from: now)
        let stale = AwardBody.allCases.filter { body in
            let age = now.timeIntervalSince(fetchedAt[body] ?? .distantPast)
            let maxAge: TimeInterval = body.ceremonyYear(year: c.year ?? 0, month: c.month ?? 1, day: c.day ?? 1) != nil ? 86_400 : 7 * 86_400
            return force || age > maxAge
        }
        guard !stale.isEmpty else { return }
        running = true
        failed = []
        for body in stale {
            let fresh = await fetch(body)
            guard !fresh.isEmpty else {
                failed.append(body)
                continue
            }
            records = records.filter { $0.body != body } + fresh
            fetchedAt[body] = Date()
            save()
        }
        running = false
    }

    /// İki adım: kurumun ödülleri, sonra 40'lık parçalar halinde kazanan ve adaylar (baş ödül ilk parçada).
    private func fetch(_ body: AwardBody) async -> [AwardRecord] {
        guard let data = await WikiClient.sparql(Awards.awardsSparql(body)) else { return [] }
        let awards = Awards.parseAwards(data)
        guard !awards.isEmpty else { return [] }
        let byId = Dictionary(awards.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let ordered = Recaps.stable(awards) { a, b in
            (a.enName.map(body.headlines.contains) ?? false) && !(b.enName.map(body.headlines.contains) ?? false)
        }
        var out: [AwardRecord] = []
        var start = 0
        while start < ordered.count {
            let batch = Array(ordered[start..<min(start + Awards.awardBatch, ordered.count)])
            if let data = await WikiClient.sparql(Awards.recordsSparql(batch.map(\.id))) {
                out += Awards.parse(body, data, awards: byId)
            }
            start += Awards.awardBatch
        }
        return out
    }

    private func save() {
        let stored = Stored(fetchedAt: Dictionary(uniqueKeysWithValues: fetchedAt.map { ($0.key.rawValue, $0.value) }), records: records)
        guard let data = try? JSONEncoder().encode(stored) else { return }
        do {
            try data.write(to: Self.file, options: .atomic)
        } catch {
            Log.store.error("Ödül arşivi yazılamadı: \(error.localizedDescription, privacy: .public)")
        }
    }
}
