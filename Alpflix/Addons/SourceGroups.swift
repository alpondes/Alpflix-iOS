import Foundation

/// Kapalı grupta görünen kaynak sayısı.
let sourceGroupPreview = 2

/// Kaynaklar ekranında aynı sürümün kaynakları bir arada (Aşama 8.9; Infuse'taki sürüm seçimi gibi): sürüm,
/// çözünürlük ile görüntü/kodlama etiketleridir (ör. "4K · DV · HDR · REMUX", "1080p · HEVC"). Gruplar ve içleri
/// genel sıralamayı (`StreamInfo.sort`: hazır, çözünürlük, boyut) korur; yalnız torrent olanlar sonda ayrı grup.
struct SourceGroup: Identifiable, Hashable {
    let key: String
    let title: String
    let items: [StreamCandidate]
    var id: String { key }
}

enum SourceGroups {
    /// Sürümü ayıran etiketler (ses etiketi Atmos sürümü ayırmaz).
    static let versionTags = ["DV", "HDR", "REMUX", "HEVC", "AV1"]
    static let torrentKey = "torrent"

    static func versionTitle(_ info: StreamInfo) -> String {
        ([info.resolutionLabel] + versionTags.filter { info.tags.contains($0) }).joined(separator: " · ")
    }

    static func make(_ items: [StreamCandidate]) -> [SourceGroup] {
        var order: [String] = []
        var groups: [String: [StreamCandidate]] = [:]
        var titles: [String: String] = [:]
        for item in items {
            let key = item.info.torrentOnly ? torrentKey : versionTitle(item.info)
            if groups[key] == nil {
                order.append(key)
                titles[key] = item.info.torrentOnly ? L.sourcesTorrentGroup : key
            }
            groups[key, default: []].append(item)
        }
        // Yalnız torrent grubu hep sonda.
        if let index = order.firstIndex(of: torrentKey) { order.append(order.remove(at: index)) }
        return order.map { SourceGroup(key: $0, title: titles[$0] ?? $0, items: groups[$0] ?? []) }
    }
}

/// Aramada gruplu sonuç (8.9): diziler ve filmler ayrı bölümlerde; önce ilk sonucun türü (TMDB ilgisine göre).
struct SearchGroup: Identifiable, Hashable {
    let type: MediaType
    let items: [MediaRef]
    var id: String { type.rawValue }
}

enum SearchGroups {
    static func make(_ results: [MediaRef]) -> [SearchGroup] {
        guard let first = results.first?.type else { return [] }
        let types: [MediaType] = first == .tv ? [.tv, .movie] : [.movie, .tv]
        return types.compactMap { type in
            let items = results.filter { $0.type == type }
            return items.isEmpty ? nil : SearchGroup(type: type, items: items)
        }
    }
}
