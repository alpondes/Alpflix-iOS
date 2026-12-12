import Foundation

/// Kaynak süzgeci (indirme seçimi ve oynatma kuralları ortak; Aşama 7.1): çözünürlük (en çok ya da tam),
/// boyut sınırı, yalnız hazır (debrid önbelleğinde).
struct SourceFilter: Hashable {
    var maxResolution: Int? = nil
    var exactResolution: Int? = nil
    var maxSizeGB: Double? = nil
    var cachedOnly = false

    func matches(_ c: StreamCandidate) -> Bool {
        if let maxResolution, c.info.resolution > maxResolution { return false }
        if let exactResolution, c.info.resolution != exactResolution { return false }
        if let maxSizeGB, let size = c.info.sizeGB, size > maxSizeGB { return false }
        if cachedOnly && !c.info.cached { return false }
        return true
    }
}

enum SourcePicking {
    /// Oynatılabilir ve indirilebilir (http) kaynaklar; yalnız torrent olanlar hariç.
    static func playable(_ candidates: [StreamCandidate]) -> [StreamCandidate] {
        candidates.filter { $0.playableURL?.scheme?.hasPrefix("http") == true && !$0.info.torrentOnly }
    }

    /// Kalite sırası (Android AutoSelector ile aynı): çözünürlük, hazır olan, HDR, büyük dosya.
    static func byQuality(_ a: StreamCandidate, _ b: StreamCandidate) -> Bool {
        if a.info.resolution != b.info.resolution { return a.info.resolution > b.info.resolution }
        if a.info.cached != b.info.cached { return a.info.cached }
        let hdrA = a.info.tags.contains("HDR") || a.info.tags.contains("DV")
        let hdrB = b.info.tags.contains("HDR") || b.info.tags.contains("DV")
        if hdrA != hdrB { return hdrA }
        return (a.info.sizeGB ?? 0) > (b.info.sizeGB ?? 0)
    }
}

/// Otomatik kaynak seçim kuralı (Android `StreamRuleConditions`): örn. "1080p, hazır, 15 GB altı". Boş koşul
/// her şeyle eşleşir.
struct SourceRule: Codable, Hashable, Identifiable {
    var id = UUID()
    /// 2160, 1080, 720, 480; nil: herhangi.
    var resolution: Int?
    var cachedOnly = true
    var maxSizeGB: Double?
    var enabled = true

    var filter: SourceFilter { SourceFilter(exactResolution: resolution, maxSizeGB: maxSizeGB, cachedOnly: cachedOnly) }
}

enum SourceRules {
    /// İlk açılışta önerilen kurallar (Android ile aynı): 1080p hazır 15 GB altı, sonra 720p hazır.
    static let defaults = [
        SourceRule(resolution: 1080, cachedOnly: true, maxSizeGB: 15),
        SourceRule(resolution: 720, cachedOnly: true),
    ]

    /// Önce aynı sürüm grubu (sıradaki bölümde aynı sürüm), sonra kurallar sırayla; ilk uyan kuralın en kaliteli
    /// kaynağı. Hiçbiri uymazsa nil (liste gösterilir).
    static func select(_ candidates: [StreamCandidate], rules: [SourceRule], preferredGroup: String? = nil) -> StreamCandidate? {
        let usable = SourcePicking.playable(candidates).sorted(by: SourcePicking.byQuality)
        if let preferredGroup, let same = usable.first(where: { $0.stream.behaviorHints?.bingeGroup == preferredGroup }) {
            return same
        }
        for rule in rules where rule.enabled {
            if let hit = usable.first(where: rule.filter.matches) { return hit }
        }
        return nil
    }

    // MARK: Kayıt (UserDefaults; cihaza özel)

    static var stored: [SourceRule] {
        get {
            guard let data = UserDefaults.standard.data(forKey: SettingsKeys.sourceRules),
                  let rules = try? JSONDecoder().decode([SourceRule].self, from: data) else { return defaults }
            return rules
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) { UserDefaults.standard.set(data, forKey: SettingsKeys.sourceRules) }
        }
    }

    /// Oynat/Devam ile açılan kaynaklarda kurallara göre kendiliğinden oynat (varsayılan açık).
    static var autoPick: Bool {
        get { UserDefaults.standard.object(forKey: SettingsKeys.sourceAutoPick) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: SettingsKeys.sourceAutoPick) }
    }
}
