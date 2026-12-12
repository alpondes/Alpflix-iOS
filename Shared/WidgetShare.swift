import Foundation
import Security

/// Uygulama ile widget eklentisi arasında özet paylaşımı (8.1, kullanıcı kararı): App Group yerine ortak anahtar
/// zinciri grubu `<TakımÖneki>com.alpflix.shared`. Bu grup her App Store profilinde zaten izinli (`TEAMID.*`),
/// Apple Developer sitesinde ayrıca kayıt gerektirmez. Özet küçük JSON; kilit açıldıktan sonra okunabilir
/// (kilit ekranı widget'ları için).
enum WidgetShare {
    private static let service = "com.alpflix.widgets"
    private static let account = "snapshot"

    /// Info.plist'teki `AppIdentifierPrefix` (derlemede `$(AppIdentifierPrefix)`, ör. "ABCDE12345.").
    /// İmzasız derlemede boş kalır; o zaman grup verilmez (paylaşım yok, hata da yok).
    static var accessGroup: String? {
        guard let prefix = Bundle.main.object(forInfoDictionaryKey: "AppIdentifierPrefix") as? String,
              prefix.count > 1, !prefix.contains("$") else { return nil }
        return prefix + "com.alpflix.shared"
    }

    private static func query() -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        if let group = accessGroup { query[kSecAttrAccessGroup as String] = group }
        return query
    }

    @discardableResult
    static func write(_ snapshot: WidgetSnapshot) -> Bool {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        guard let data = try? encoder.encode(snapshot) else { return false }
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
        ]
        let status = SecItemUpdate(query() as CFDictionary, attributes as CFDictionary)
        if status == errSecSuccess { return true }
        guard status == errSecItemNotFound else { return false }
        var add = query()
        add.merge(attributes) { _, new in new }
        return SecItemAdd(add as CFDictionary, nil) == errSecSuccess
    }

    static func read() -> WidgetSnapshot? {
        var q = query()
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return try? decoder.decode(WidgetSnapshot.self, from: data)
    }
}
