import Foundation

enum AddonError: Error {
    case invalidManifest
}

/// Stremio eklenti protokolü: manifest, kaynaklar (stream) ve altyazılar.
enum AddonClient {
    static func fetchManifest(_ url: String) async throws -> AddonManifest {
        var text = url.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("stremio://") { text = "https://" + text.dropFirst("stremio://".count) }
        if !text.hasSuffix("manifest.json") { text = text.hasSuffix("/") ? text + "manifest.json" : text + "/manifest.json" }
        guard let manifestUrl = URL(string: text) else { throw HTTPError.badURL }
        let data = try await HTTP.data(manifestUrl, timeout: 15)
        guard let manifest = try? HTTP.plainDecoder.decode(AddonManifest.self, from: data) else { throw AddonError.invalidManifest }
        return manifest
    }

    static func normalizedManifestUrl(_ url: String) -> String {
        var text = url.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("stremio://") { text = "https://" + text.dropFirst("stremio://".count) }
        if !text.hasSuffix("manifest.json") { text = text.hasSuffix("/") ? text + "manifest.json" : text + "/manifest.json" }
        return text
    }

    /// Stremio kimliği: film "tt123", bölüm "tt123:1:5".
    static func stremioId(imdb: String, season: Int?, episode: Int?) -> String {
        if let season, let episode { return "\(imdb):\(season):\(episode)" }
        return imdb
    }

    static func streams(_ addon: InstalledAddon, type: String, id: String) async -> [StreamCandidate] {
        await streamsChecked(addon, type: type, id: id).items
    }

    /// Kaynaklar ve isteğin ölçümü (eklenti uyarıları, 8.10). Sorun metni adres içermez.
    static func streamsChecked(_ addon: InstalledAddon, type: String, id: String) async -> (items: [StreamCandidate], check: AddonCheck) {
        let started = Date()
        func check(_ problem: String?) -> AddonCheck {
            AddonCheck(at: started, ms: Int(Date().timeIntervalSince(started) * 1000), problem: problem)
        }
        guard let url = URL(string: "\(addon.baseUrl)/stream/\(type)/\(id).json") else { return ([], check(L.subtitleUnreadable)) }
        let data: Data
        do {
            data = try await HTTP.data(url, timeout: 25)
        } catch HTTPError.status(let code) {
            return ([], check(L.subtitleHTTP(code)))
        } catch let error as URLError where error.code == .timedOut {
            return ([], check(L.subtitleTimeout))
        } catch is CancellationError {
            return ([], check(nil))
        } catch let error as URLError where error.code == .cancelled {
            return ([], check(nil))
        } catch {
            return ([], check(L.subtitleNetwork))
        }
        guard let response = try? HTTP.plainDecoder.decode(StreamsResponse.self, from: data) else { return ([], check(L.subtitleUnreadable)) }
        let items = (response.streams ?? []).map { StreamCandidate(addonName: addon.manifest.name, stream: $0, info: StreamInfo.parse($0)) }
        return (items, check(nil))
    }

    /// Bir eklentinin altyazıları ve sonucu (menüde gösterilir: kaç altyazı ya da neden boş).
    /// Dosyanın parmak izi varsa Stremio gibi `videoHash`, `videoSize`, `filename` ek parametreleriyle
    /// sorulur (aynı sürüme ait altyazı öne gelir); boş dönerse yalın, sonra yalnız dosya adıyla.
    static func subtitles(_ addon: InstalledAddon, type: String, id: String, filename: String?, fingerprint: VideoFingerprint? = nil) async -> SubtitleResult {
        var extras: [(String, String)] = []
        if let fingerprint {
            extras.append(("videoHash", fingerprint.hash))
            extras.append(("videoSize", String(fingerprint.size)))
        }
        if let filename, !filename.isEmpty { extras.append(("filename", filename)) }
        if fingerprint != nil, let extra = extraPath(extras) {
            let matched = await subtitleQuery(addon, path: "\(type)/\(id)/\(extra)")
            if !matched.items.isEmpty { return matched }
        }
        var result = await subtitleQuery(addon, path: "\(type)/\(id)")
        if result.items.isEmpty, result.problem == nil, let filename, !filename.isEmpty,
           let extra = extraPath([("filename", filename)]) {
            let retry = await subtitleQuery(addon, path: "\(type)/\(id)/\(extra)")
            if !retry.items.isEmpty { result = retry }
        }
        return result
    }

    /// "videoHash=…&filename=…" (değerler kodlu); boşsa nil.
    static func extraPath(_ extras: [(String, String)]) -> String? {
        let parts = extras.compactMap { key, value -> String? in
            guard !value.isEmpty, let encoded = value.addingPercentEncoding(withAllowedCharacters: queryValueAllowed) else { return nil }
            return "\(key)=\(encoded)"
        }
        return parts.isEmpty ? nil : parts.joined(separator: "&")
    }

    private static let queryValueAllowed: CharacterSet = {
        var set = CharacterSet.alphanumerics
        set.insert(charactersIn: "-._~")
        return set
    }()

    private static func subtitleQuery(_ addon: InstalledAddon, path: String) async -> SubtitleResult {
        let name = addon.manifest.name
        guard let url = URL(string: "\(addon.baseUrl)/subtitles/\(path).json") else {
            return SubtitleResult(addon: name, items: [], problem: L.subtitleUnreadable)
        }
        let data: Data
        do {
            data = try await HTTP.data(url, timeout: 30)
        } catch HTTPError.status(let code) {
            return SubtitleResult(addon: name, items: [], problem: L.subtitleHTTP(code))
        } catch let error as URLError where error.code == .timedOut {
            return SubtitleResult(addon: name, items: [], problem: L.subtitleTimeout)
        } catch {
            return SubtitleResult(addon: name, items: [], problem: L.subtitleNetwork)
        }
        guard let response = try? HTTP.plainDecoder.decode(SubtitlesResponse.self, from: data) else {
            return SubtitleResult(addon: name, items: [], problem: L.subtitleUnreadable)
        }
        return SubtitleResult(addon: name, items: response.subtitles ?? [], problem: nil)
    }

    /// Bütün etkin ve uygun eklentilerden kaynaklar (paralel), sıralı.
    static func allStreams(_ addons: [InstalledAddon], type: String, id: String) async -> [StreamCandidate] {
        await allStreamsReport(addons, type: type, id: id).items
    }

    /// Kaynaklar ve her eklentinin bu yüklemedeki sonucu; sonuçlar eklenti uyarıları için kaydedilir (8.10).
    static func allStreamsReport(_ addons: [InstalledAddon], type: String, id: String) async -> (items: [StreamCandidate], reports: [AddonReport]) {
        let usable = addons.filter { $0.enabled && $0.manifest.supports("stream", type: type, id: id) }
        let results = await withTaskGroup(of: (InstalledAddon, [StreamCandidate], AddonCheck).self) { group in
            for addon in usable {
                group.addTask {
                    let result = await streamsChecked(addon, type: type, id: id)
                    return (addon, result.items, result.check)
                }
            }
            var all: [(InstalledAddon, [StreamCandidate], AddonCheck)] = []
            for await item in group { all.append(item) }
            return all
        }
        var items: [StreamCandidate] = []
        var reports: [AddonReport] = []
        for (addon, found, check) in results {
            items += found
            reports.append(AddonReport(name: addon.manifest.name, ms: check.ms, problem: check.problem))
            await AddonHealth.shared.record(addon, check)
        }
        return (StreamInfo.sort(items), reports.sorted { $0.name < $1.name })
    }

    /// Altyazı sunan bütün etkin eklentilerden (paralel); her eklentinin sonucu ayrı.
    static func allSubtitles(_ addons: [InstalledAddon], type: String, id: String, filename: String? = nil, fingerprint: VideoFingerprint? = nil) async -> [SubtitleResult] {
        let usable = addons.filter { $0.enabled && $0.manifest.supports("subtitles", type: type, id: id) }
        return await withTaskGroup(of: SubtitleResult.self) { group in
            for addon in usable { group.addTask { await subtitles(addon, type: type, id: id, filename: filename, fingerprint: fingerprint) } }
            var all: [SubtitleResult] = []
            for await result in group { all.append(result) }
            return all.sorted { $0.addon < $1.addon }
        }
    }
}

/// Bir eklentinin altyazı sorgusunun sonucu.
struct SubtitleResult: Hashable {
    let addon: String
    let items: [AddonSubtitle]
    /// Boşsa neden (HTTP hatası, zaman aşımı, okunamayan yanıt).
    let problem: String?

    var summary: String {
        if let problem { return L.subtitleProblem(addon, problem) }
        return L.subtitleCount(addon, items.count)
    }
}
