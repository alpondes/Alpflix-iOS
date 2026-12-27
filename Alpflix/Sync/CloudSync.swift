import Foundation
import UIKit

/// iCloud eşitlemesi (3.40, kullanıcı isteği): iPhone, iPad ve Mac aynı Apple hesabında Wi-Fi'ye gerek kalmadan, sürekli eşitlenir.
/// Taşıyıcı iCloud anahtar-değer deposu (`NSUbiquitousKeyValueStore`; en çok 1 MB, sunucu ya da giriş yok). Her cihaz yalnız kendi
/// anahtarına (`sync1|<profil>|<cihaz>`) Wi-Fi eşitlemesiyle aynı belgeyi (`SyncDoc`) sıkıştırıp yazar, öbür cihazlarınkini aynı
/// birleştirme kurallarıyla (`SyncMerge`, `SyncAddons`) uygular. Kendi anahtarına yalnız kütüphanesi değişince yazar: döngü olmaz.
/// Profiller adla eşleşir (Wi-Fi eşitlemesi gibi). Android bu eşitlemeye girmez (Wi-Fi eşitlemesi sürer).
@MainActor
@Observable
final class CloudSyncEngine {
    static let shared = CloudSyncEngine()

    enum Problem { case noAccount, tooLarge, locked }

    var enabled: Bool {
        didSet {
            defaults.set(enabled, forKey: SettingsKeys.cloudSync)
            if enabled { refresh() }
        }
    }
    private(set) var lastSync: Date?
    private(set) var lastChanges = 0
    /// Bu profilin iCloud'da kapladığı yer (bütün cihazların belgeleri, bayt).
    private(set) var storedBytes = 0
    /// Öbür cihazların adları.
    private(set) var devices: [String] = []
    private(set) var problem: Problem?

    @ObservationIgnored private weak var store: LibraryStore?
    @ObservationIgnored private weak var profiles: ProfileStore?
    @ObservationIgnored private let kv = NSUbiquitousKeyValueStore.default
    @ObservationIgnored private let defaults = UserDefaults.standard
    @ObservationIgnored private var observer: NSObjectProtocol?

    private init() {
        enabled = (UserDefaults.standard.object(forKey: SettingsKeys.cloudSync) as? Bool) ?? true
        let last = UserDefaults.standard.double(forKey: SettingsKeys.cloudSyncLast)
        lastSync = last > 0 ? Date(timeIntervalSince1970: last) : nil
    }

    func configure(store: LibraryStore, profiles: ProfileStore) {
        self.store = store
        self.profiles = profiles
        if observer == nil {
            observer = NotificationCenter.default.addObserver(
                forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: kv, queue: .main
            ) { [weak self] _ in
                Task { @MainActor in self?.pull() }
            }
        }
        refresh()
    }

    /// Açılışta ve öne gelince: iCloud'dan son hâl istenir, öbür cihazlarınki uygulanır, değiştiyse bizimki yazılır.
    func refresh() {
        guard enabled else { return }
        kv.synchronize()
        pull()
    }

    /// Yerel değişiklik (birikmeli; `LanSyncEngine.configure`'daki bekleme).
    func localChanged() { push() }

    private var deviceId: String { LanSyncEngine.shared.deviceId }

    private var prefix: String? {
        guard let name = profiles?.active.name else { return nil }
        return CloudSyncCodec.prefix(profile: name)
    }

    private func pull() {
        guard enabled, let store, let profiles, let prefix else { return }
        guard profiles.unlocked else {
            problem = .locked
            return
        }
        problem = FileManager.default.ubiquityIdentityToken == nil ? .noAccount : nil
        let myKey = prefix + deviceId
        var names: [String] = []
        var changes = 0
        var read = false
        for (key, value) in kv.dictionaryRepresentation where key.hasPrefix(prefix) && key != myKey {
            guard let data = value as? Data, let doc = CloudSyncCodec.decode(data),
                  doc.v == 1, SyncMerge.sameProfile(doc.profile, profiles.active.name) else { continue }
            read = true
            if !doc.deviceName.isEmpty { names.append(doc.deviceName) }
            let local = store.syncDoc(device: deviceId, deviceName: deviceName, profile: profiles.active.name)
            changes += store.applySync(doc, local: local)
            addMissingAddons(store.applyAddonSync(doc, local: local), store: store)
        }
        devices = names.sorted()
        if read {
            lastChanges = changes
            let now = Date()
            lastSync = now
            defaults.set(now.timeIntervalSince1970, forKey: SettingsKeys.cloudSyncLast)
        }
        push()
        updateSize()
    }

    private func push() {
        guard enabled, let store, let profiles, profiles.unlocked, let prefix else { return }
        let fingerprintKey = SettingsKeys.cloudSyncUploaded + prefix
        let fingerprint = store.syncFingerprint
        guard defaults.string(forKey: fingerprintKey) != fingerprint else { return }
        let doc = store.syncDoc(device: deviceId, deviceName: deviceName, profile: profiles.active.name)
        let otherDevices = kv.dictionaryRepresentation.keys.filter { $0.hasPrefix(prefix) && $0 != prefix + deviceId }.count
        guard let data = CloudSyncCodec.encode(doc, budget: CloudSyncCodec.budget(devices: otherDevices + 1)) else {
            problem = .tooLarge
            return
        }
        kv.set(data, forKey: prefix + deviceId)
        defaults.set(fingerprint, forKey: fingerprintKey)
        lastSync = Date()
        defaults.set(lastSync?.timeIntervalSince1970 ?? 0, forKey: SettingsKeys.cloudSyncLast)
        updateSize()
    }

    private func updateSize() {
        guard let prefix else { return }
        storedBytes = kv.dictionaryRepresentation.reduce(0) { sum, item in
            item.key.hasPrefix(prefix) ? sum + ((item.value as? Data)?.count ?? 0) : sum
        }
    }

    /// Eksik eklentiler: manifest ağdan alınıp eklenir (Wi-Fi eşitlemesindeki gibi).
    private func addMissingAddons(_ addons: [SyncAddon], store: LibraryStore) {
        guard !addons.isEmpty else { return }
        Task { @MainActor in
            for addon in addons {
                guard let manifest = try? await AddonClient.fetchManifest(addon.url) else { continue }
                store.addAddon(InstalledAddon(manifestUrl: AddonClient.normalizedManifestUrl(addon.url), manifest: manifest, enabled: true))
            }
        }
    }

    private var deviceName: String { UIDevice.current.name }
}

/// iCloud belgesinin kodlanması (testli): sıralı JSON + zlib. Sığmazsa en eski izlemelerden başlayarak kırpılır (öbür cihazda
/// zaten olanlar; yerelde hiçbir şey silinmez). İlerleme kayıtları da en eskiden kırpılır.
enum CloudSyncCodec {
    /// iCloud anahtar-değer deposunun sınırı 1 MB; pay bırakılır.
    static let totalBudget = 900 * 1024

    static func prefix(profile: String) -> String {
        "sync1|" + profile.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(with: Locale(identifier: "tr_TR")) + "|"
    }

    /// Cihaz başına pay.
    static func budget(devices: Int) -> Int { totalBudget / max(2, devices) }

    static func encode(_ doc: SyncDoc, budget: Int) -> Data? {
        var doc = doc
        doc.events.sort { $0.watchedAt > $1.watchedAt }
        doc.progress.sort { $0.updatedAt > $1.updatedAt }
        for _ in 0..<12 {
            guard let data = compressed(doc) else { return nil }
            if data.count <= budget { return data }
            guard doc.events.count > 1 || doc.progress.count > 1 else { return nil }
            doc.events = Array(doc.events.prefix(doc.events.count * 3 / 4))
            if doc.progress.count > 50 { doc.progress = Array(doc.progress.prefix(doc.progress.count * 3 / 4)) }
        }
        return nil
    }

    static func decode(_ data: Data) -> SyncDoc? {
        guard let plain = try? (data as NSData).decompressed(using: .zlib) as Data else { return nil }
        return try? JSONDecoder().decode(SyncDoc.self, from: plain)
    }

    private static func compressed(_ doc: SyncDoc) -> Data? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        guard let json = try? encoder.encode(doc) else { return nil }
        return try? (json as NSData).compressed(using: .zlib) as Data
    }
}
