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
