import CryptoKit
import Foundation
import Observation

/// Bir eklentinin kaynak isteğinin sonucu (Aşama 8.10).
struct AddonCheck: Codable, Equatable {
    var at: Date
    /// Yanıt süresi (ms).
    var ms: Int
    /// nil: yanıt geldi; değilse neden (`L.subtitleHTTP` vb. gibi kısa Türkçe metin). Adres yazılmaz.
    var problem: String?

    var ok: Bool { problem == nil }
}

/// Eklenti uyarıları: kaynak istekleri ölçülür; son denemelere göre "yanıt vermiyor" ya da "yavaş" işareti.
/// Kayıt anahtarı eklenti adresinin SHA-256 özetidir (adres debrid anahtarı içerebilir; ikinci kez saklanmaz).
enum AddonStatus: Equatable {
    case unknown, ok
    case slow(seconds: Int)
    case failing(problem: String)
}

enum AddonHealthRules {
    /// En çok bu kadar deneme tutulur.
    static let keep = 10
    /// Yanıtların ortancası bundan uzunsa yavaş (ms).
    static let slowMs = 8_000
    /// Bu süreyi aşan tek istek de bu yüklemede "yavaş" diye gösterilir.
    static let slowSingleMs = 10_000

    /// Son iki deneme başarısızsa yanıt vermiyor; son 5 başarılı yanıtın ortancası uzunsa yavaş.
    static func status(_ history: [AddonCheck]) -> AddonStatus {
        guard let last = history.last else { return .unknown }
        let recent = history.suffix(2)
        if recent.count == 2, recent.allSatisfy({ !$0.ok }), let problem = last.problem { return .failing(problem: problem) }
        let times = history.filter(\.ok).suffix(5).map(\.ms).sorted()
        if times.count >= 2 {
            let median = times[times.count / 2]
            if median > slowMs { return .slow(seconds: Int((Double(median) / 1000).rounded())) }
        }
        return .ok
    }

    static func key(_ manifestUrl: String) -> String {
        SHA256.hash(data: Data(manifestUrl.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}

@MainActor
@Observable
final class AddonHealth {
    static let shared = AddonHealth()

    private(set) var history: [String: [AddonCheck]]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: SettingsKeys.addonHealth),
           let saved = try? JSONDecoder().decode([String: [AddonCheck]].self, from: data) {
            history = saved
        } else {
            history = [:]
        }
    }

    @ObservationIgnored private let defaults: UserDefaults

    func record(_ addon: InstalledAddon, _ check: AddonCheck) {
        let key = AddonHealthRules.key(addon.manifestUrl)
        var list = history[key] ?? []
        list.append(check)
        history[key] = Array(list.suffix(AddonHealthRules.keep))
        if let data = try? JSONEncoder().encode(history) { defaults.set(data, forKey: SettingsKeys.addonHealth) }
    }

    func status(_ addon: InstalledAddon) -> AddonStatus {
        AddonHealthRules.status(history[AddonHealthRules.key(addon.manifestUrl)] ?? [])
    }
}

/// Bu yüklemede bir eklentinin sonucu (kaynaklar ekranındaki uyarı satırı).
struct AddonReport: Hashable {
    let name: String
    let ms: Int
    let problem: String?

    /// Uyarı metni; sorun yoksa nil.
    var warning: String? {
        if let problem { return L.addonNoResponse(name, problem) }
        if ms > AddonHealthRules.slowSingleMs { return L.addonSlowNow(name, Int((Double(ms) / 1000).rounded())) }
        return nil
    }
}
