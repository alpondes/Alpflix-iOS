import Foundation
import SwiftUI

/// Bütün kullanıcı verisi: cihazda tek JSON dosyası (Application Support/alpflix.json). Hesap yok, sunucu yok.
@MainActor
@Observable
final class LibraryStore {
    // Veri alanları ayrı ayrı izlenir (@Observable): bir alan değişince yalnız onu okuyan ekranlar yenilenir.
    // Diskteki biçim değişmedi: hepsi birlikte `AppData` olarak yazılır ve okunur.
    private(set) var titles: [String: TrackedTitle] = [:]
    private(set) var events: [WatchEvent] = []
    private(set) var progress: [String: PlaybackProgress] = [:]
    private(set) var addons: [InstalledAddon] = []
    private(set) var dismissedContinue: [String: Date] = [:]
    private(set) var reminderItems: [Reminder] = []
    private(set) var lists: [UserList] = []
    private(set) var hidden: [String: MediaRef] = [:]
    private(set) var followingPeople: [FollowedPerson] = []
    private(set) var homeOrder: [String] = []
    private(set) var homeHidden: [String] = []
    private(set) var facts: [String: TitleFacts] = [:]
    private(set) var syncStatusAt: [String: Int64] = [:]
    private(set) var syncDeletions: [SyncDeletion] = []
    private(set) var syncAddonAt: [String: Int64] = [:]
    private(set) var syncAddonRemovals: [SyncAddon] = []
    private(set) var pinned: [MediaRef] = []

    /// Diske yazılan bütün veri (anlık görüntü).
    var data: AppData {
        var d = AppData()
        d.titles = titles
        d.events = events
        d.progress = progress
        d.addons = addons
        d.dismissedContinue = dismissedContinue
        d.reminders = reminderItems
        d.lists = lists
        d.hidden = hidden
        d.following = followingPeople
        d.homeOrder = homeOrder
        d.homeHidden = homeHidden
        d.facts = facts
        d.syncStatusAt = syncStatusAt
        d.syncDeletions = syncDeletions
        d.syncAddonAt = syncAddonAt
        d.syncAddonRemovals = syncAddonRemovals
        d.pinned = pinned
        return d
    }

    /// Yalnız değişen alanlar atanır (değişmeyen alanı okuyan ekran yenilenmez).
    private func assign(_ d: AppData) {
        if d.titles != titles { titles = d.titles }
        if d.events != events { events = d.events }
        if d.progress != progress { progress = d.progress }
        if d.addons != addons { addons = d.addons }
        if d.dismissedContinue != dismissedContinue { dismissedContinue = d.dismissedContinue }
        if d.reminders != reminderItems { reminderItems = d.reminders }
        if d.lists != lists { lists = d.lists }
        if d.hidden != hidden { hidden = d.hidden }
        if d.following != followingPeople { followingPeople = d.following }
        if d.homeOrder != homeOrder { homeOrder = d.homeOrder }
        if d.homeHidden != homeHidden { homeHidden = d.homeHidden }
        if d.facts != facts { facts = d.facts }
        if d.syncStatusAt != syncStatusAt { syncStatusAt = d.syncStatusAt }
        if d.syncDeletions != syncDeletions { syncDeletions = d.syncDeletions }
        if d.syncAddonAt != syncAddonAt { syncAddonAt = d.syncAddonAt }
        if d.syncAddonRemovals != syncAddonRemovals { syncAddonRemovals = d.syncAddonRemovals }
        if d.pinned != pinned { pinned = d.pinned }
    }

    /// Uygulamanın etkin kütüphanesi (Kestirmeler ve Spotlight için; 9.2).
    static weak var current: LibraryStore?

    /// Her yerel değişiklikte (Wi-Fi eşitlemesi dinler).
    @ObservationIgnored var onChange: (() -> Void)?

    @ObservationIgnored private var fileURL: URL
    /// Etkin profilin veri dosyasının adı (haberler aynı adla ayrı dosyada; 3.37).
    var dataFileName: String { fileURL.lastPathComponent }

    @ObservationIgnored private var saveTask: Task<Void, Never>?

    /// Profilin veri dosyası (Application Support).
    nonisolated static func fileURL(_ name: String) -> URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent(name)
    }

    init(fileName: String = "alpflix.json") {
        fileURL = Self.fileURL(fileName)
        read()
    }

    /// Başka profilin dosyasına geçer: bekleyen yazma hemen yapılır, yeni dosya okunur.
    func load(fileName: String) {
        saveTask?.cancel()
        Self.write(data, to: fileURL)
        fileURL = Self.fileURL(fileName)
        assign(AppData())
        read()
    }

    private func read() {
        guard let bytes = try? Data(contentsOf: fileURL) else { return }
        do {
            assign(try JSONDecoder().decode(AppData.self, from: bytes))
        } catch {
            // Okunamayan dosya üzerine yazılmasın: kenara alınır, kullanıcıya söylenir.
            Log.store.error("Veri dosyası okunamadı: \(error.localizedDescription, privacy: .public)")
            let aside = fileURL.deletingLastPathComponent().appendingPathComponent("alpflix-okunamayan-\(Int(Date().timeIntervalSince1970)).json")
            do { try bytes.write(to: aside) } catch { Log.store.error("Okunamayan dosya kenara alınamadı: \(error.localizedDescription, privacy: .public)") }
            AppAlert.shared.show(L.dataReadFailed)
        }
    }

    private func mutate(_ change: (inout AppData) -> Void) {
        var d = data
        change(&d)
        assign(d)
        scheduleSave()
        onChange?()
    }

    /// JSON olarak yazar; başarısızsa kaydeder ve false döner.
    @discardableResult
    nonisolated static func write(_ snapshot: AppData, to url: URL) -> Bool {
        do {
            let bytes = try JSONEncoder().encode(snapshot)
            try bytes.write(to: url, options: .atomic)
            return true
        } catch {
            Log.store.error("Veri yazılamadı: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    /// Kısa bekleyip diske yazar (art arda değişikliklerde tek yazma).
    private func scheduleSave() {
        saveTask?.cancel()
        let snapshot = data
        let url = fileURL
        saveTask = Task.detached(priority: .utility) {
            try? await Task.sleep(nanoseconds: 400_000_000)
            if Task.isCancelled { return }
            if !Self.write(snapshot, to: url) {
                await MainActor.run { AppAlert.shared.show(L.dataSaveFailed) }
            }
        }
    }

    // MARK: Kütüphane

    func tracked(_ ref: MediaRef) -> TrackedTitle? { titles[ref.id] }

    func status(_ ref: MediaRef) -> TitleStatus? { titles[ref.id]?.status }

    func setStatus(_ ref: MediaRef, _ status: TitleStatus?, imdbId: String? = nil) {
        mutate { d in
            d.syncStatusAt[ref.id] = Date().ms
            if status == nil {
                d.titles[ref.id] = nil
            } else {
                var entry = d.titles[ref.id] ?? TrackedTitle(ref: ref, imdbId: imdbId, status: nil, addedAt: Date())
                entry.status = status
                entry.ref = merged(entry.ref, ref)
                if let imdbId { entry.imdbId = imdbId }
                d.titles[ref.id] = entry
            }
        }
    }

    func titles(with status: TitleStatus) -> [TrackedTitle] {
        titles.values.filter { $0.status == status }.sorted { $0.addedAt > $1.addedAt }
    }

    /// Kart bilgisi eksikse (yedekten gelen) TMDB'den gelenle tamamlar.
    /// Kart bilgisi eksikse (yedekten/Trakt'tan gelen) TMDB'den gelenle tamamlar: kütüphane, listeler ve kaldığın yerler.
    func updateRef(_ ref: MediaRef) {
        let titleChange = titles[ref.id].map { merged($0.ref, ref) }.flatMap { $0 != titles[ref.id]?.ref ? $0 : nil }
        let listChange = lists.contains { $0.items.contains { $0.ref.id == ref.id && merged($0.ref, ref) != $0.ref } }
        let progressChange = progress.values.contains { $0.ref.id == ref.id && merged($0.ref, ref) != $0.ref }
        guard titleChange != nil || listChange || progressChange else { return }
        mutate { d in
            if let titleChange { d.titles[ref.id]?.ref = titleChange }
            for i in d.lists.indices {
                for j in d.lists[i].items.indices where d.lists[i].items[j].ref.id == ref.id {
                    d.lists[i].items[j].ref = self.merged(d.lists[i].items[j].ref, ref)
                }
            }
            for key in d.progress.keys where d.progress[key]?.ref.id == ref.id {
                if let old = d.progress[key]?.ref { d.progress[key]?.ref = self.merged(old, ref) }
            }
        }
    }

    /// Afişi olmayan yapımlar (kütüphane, listeler, kaldığın yerler), en çok [limit] tane.
    func refsMissingPoster(limit: Int = 40) -> [MediaRef] {
        var seen = Set<String>()
        var result: [MediaRef] = []
        let all = titles.values.map(\.ref) + lists.flatMap { $0.items.map(\.ref) } + progress.values.map(\.ref)
        for ref in all where ref.posterPath == nil && seen.insert(ref.id).inserted {
            result.append(ref)
            if result.count >= limit { break }
        }
        return result
    }

    /// Eksik afiş ve adları TMDB'den tamamlar (ana sayfa açılınca, arka planda).
    func fillMissingPosters() async {
        let refs = refsMissingPoster()
        let details: [TMDBDetail?] = await refs.concurrentMap { try? await TMDBClient.shared.detail($0.type, $0.tmdbId) }
        for (ref, detail) in zip(refs, details) {
            if let detail { updateRef(detail.ref(ref.type)) }
        }
    }

    private func merged(_ old: MediaRef, _ new: MediaRef) -> MediaRef {
        MediaRef(
            tmdbId: old.tmdbId,
            type: old.type,
            title: new.title.isEmpty ? old.title : new.title,
            posterPath: new.posterPath ?? old.posterPath,
            backdropPath: new.backdropPath ?? old.backdropPath,
            year: new.year ?? old.year
        )
    }

    // MARK: İzleme geçmişi

    func isMovieWatched(_ id: Int) -> Bool {
        events.contains { $0.type == .movie && $0.tmdbId == id }
    }

    func watchedEpisodes(_ tvId: Int) -> Set<EpisodeRef> {
        Set(events.compactMap { (e: WatchEvent) -> EpisodeRef? in
            guard e.type == .tv, e.tmdbId == tvId, let s = e.season, let n = e.episode else { return nil }
            return EpisodeRef(season: s, episode: n)
        })
    }

    /// Film ya da bölüm izlendi / izlenmedi. Bölüm izlenince "İzleyeceğim" / "Beklemede" dizi "İzliyorum" olur.
    func setWatched(_ ref: MediaRef, season: Int? = nil, episode: Int? = nil, watched: Bool, imdbId: String? = nil, at: Date = Date()) {
        mutate { d in
            if watched {
                d.events.append(WatchEvent(tmdbId: ref.tmdbId, type: ref.type, season: season, episode: episode, watchedAt: at))
                d.progress[PlaybackProgress.key(ref.tmdbId, ref.type, season, episode)] = nil
                var entry = d.titles[ref.id] ?? TrackedTitle(ref: ref, imdbId: imdbId, status: nil, addedAt: Date())
                let before = entry.status
                if ref.type == .movie {
                    entry.status = .COMPLETED
                } else if entry.status == nil || entry.status == .PLAN_TO_WATCH || entry.status == .ON_HOLD {
                    entry.status = .WATCHING
                }
                if entry.status != before { d.syncStatusAt[ref.id] = Date().ms }
                if let imdbId { entry.imdbId = imdbId }
                d.titles[ref.id] = entry
            } else {
                d.events.removeAll { $0.tmdbId == ref.tmdbId && $0.type == ref.type && $0.season == season && $0.episode == episode }
                Self.noteDeletion(&d, SyncDeletion(tmdbId: ref.tmdbId, type: ref.type.rawValue, season: season, episode: episode, at: Date().ms))
            }
        }
    }

    /// Birden çok bölüm birden izlendi ("Buraya kadar izledim", "Sezonu izledim"): izlenmemiş olanlar eklenir.
    func markEpisodes(_ ref: MediaRef, _ episodes: [EpisodeRef], imdbId: String?, at: Date) {
        let watched = watchedEpisodes(ref.tmdbId)
        let missing = episodes.filter { !watched.contains($0) }
        guard !missing.isEmpty else { return }
        mutate { d in
            for e in missing {
                d.events.append(WatchEvent(tmdbId: ref.tmdbId, type: .tv, season: e.season, episode: e.episode, watchedAt: at))
                d.progress[PlaybackProgress.key(ref.tmdbId, .tv, e.season, e.episode)] = nil
            }
            var entry = d.titles[ref.id] ?? TrackedTitle(ref: ref, imdbId: imdbId, status: nil, addedAt: Date())
            if entry.status == nil || entry.status == .PLAN_TO_WATCH || entry.status == .ON_HOLD {
                entry.status = .WATCHING
                d.syncStatusAt[ref.id] = Date().ms
            }
            if let imdbId { entry.imdbId = imdbId }
            d.titles[ref.id] = entry
        }
    }

    /// Bir sezonun bütün izlemelerini kaldırır.
    func unmarkSeason(_ ref: MediaRef, season: Int) {
        mutate { d in
            let removed = d.events.filter { $0.type == .tv && $0.tmdbId == ref.tmdbId && $0.season == season }
            d.events.removeAll { $0.type == .tv && $0.tmdbId == ref.tmdbId && $0.season == season }
            let now = Date().ms
            for e in Set(removed.compactMap { $0.episode }) {
                Self.noteDeletion(&d, SyncDeletion(tmdbId: ref.tmdbId, type: "tv", season: season, episode: e, at: now))
            }
        }
    }

    private static func noteDeletion(_ d: inout AppData, _ deletion: SyncDeletion) {
        let now = Date().ms
        d.syncDeletions.removeAll { $0.key == deletion.key || now - $0.at > SyncMerge.keepMs }
        d.syncDeletions.append(deletion)
    }

    // MARK: Wi-Fi eşitleme

    /// Etkin profilin eşitleme belgesi.
    func syncDoc(device: String, deviceName: String, profile: String) -> SyncDoc {
        var doc = SyncDoc(device: device, deviceName: deviceName, profile: profile)
        let now = Date().ms
        doc.progress = progress.values.map { p in
            SyncProgress(tmdbId: p.ref.tmdbId, type: p.ref.type.rawValue, season: p.season, episode: p.episode,
                         positionMs: p.positionMs, durationMs: p.durationMs, updatedAt: p.updatedAt.ms,
                         title: p.ref.title, poster: p.ref.posterPath, year: p.ref.year, imdbId: p.imdbId)
        }
        doc.events = events.map { SyncEvent(tmdbId: $0.tmdbId, type: $0.type.rawValue, season: $0.season, episode: $0.episode, watchedAt: $0.watchedAt.ms) }
        doc.eventDeletions = syncDeletions.filter { now - $0.at <= SyncMerge.keepMs }
        doc.statuses = titles.values.map { t in
            SyncStatus(tmdbId: t.ref.tmdbId, type: t.ref.type.rawValue, status: t.status?.rawValue, at: syncStatusAt[t.ref.id] ?? 0,
                       title: t.ref.title, poster: t.ref.posterPath, year: t.ref.year, imdbId: t.imdbId)
        }
        // Kütüphaneden çıkarılanlar (durum kaldırıldı): öbür cihazda da kalksın.
        for (key, at) in syncStatusAt where titles[key] == nil {
            let parts = key.split(separator: ":")
            guard parts.count == 2, let id = Int(parts[1]) else { continue }
            doc.statuses.append(SyncStatus(tmdbId: id, type: String(parts[0]), status: nil, at: at))
        }
        doc.dismissed = dismissedContinue.map { SyncDismissal(key: $0.key, at: $0.value.ms) }
        doc.addons = addons.map { SyncAddon(url: $0.manifestUrl, at: syncAddonAt[SyncAddons.key($0.manifestUrl)] ?? 0) }
            + syncAddonRemovals.filter { now - $0.at <= SyncMerge.keepMs }
        return doc
    }

    /// Gelen belgeyi uygular; değişen kayıt sayısı.
    @discardableResult
    func applySync(_ incoming: SyncDoc, local: SyncDoc) -> Int {
        let plan = SyncMerge.plan(local: local, incoming: incoming, now: Date().ms)
        let dismissed = Dictionary(plan.dismissed.map { ($0.key, Date(ms: $0.at)) }, uniquingKeysWith: { a, b in max(a, b) })
        let dismissedChanged = dismissed.mapValues(\.ms) != dismissedContinue.mapValues(\.ms)
        let deletionsChanged = Set(plan.deletions) != Set(syncDeletions)
        guard plan.changes > 0 || dismissedChanged || deletionsChanged else { return 0 }
        mutate { d in
            for p in plan.progressToUpsert {
                guard let type = MediaType(rawValue: p.type) else { continue }
                let existing = d.titles["\(p.type):\(p.tmdbId)"]?.ref
                let ref = existing ?? MediaRef(tmdbId: p.tmdbId, type: type, title: p.title, posterPath: p.poster, backdropPath: nil, year: p.year)
                let item = PlaybackProgress(ref: ref, imdbId: p.imdbId, season: p.season, episode: p.episode,
                                            positionMs: p.positionMs, durationMs: p.durationMs, updatedAt: Date(ms: p.updatedAt))
                d.progress[item.key] = item
            }
            for del in plan.deletionsToApply {
                d.events.removeAll { e in
                    e.tmdbId == del.tmdbId && e.type.rawValue == del.type && e.season == del.season && e.episode == del.episode && e.watchedAt.ms <= del.at
                }
            }
            for e in plan.eventsToAdd {
                guard let type = MediaType(rawValue: e.type) else { continue }
                d.events.append(WatchEvent(tmdbId: e.tmdbId, type: type, season: e.season, episode: e.episode, watchedAt: Date(ms: e.watchedAt)))
            }
            for s in plan.statusesToSet {
                guard let type = MediaType(rawValue: s.type) else { continue }
                let key = "\(s.type):\(s.tmdbId)"
                if let status = s.status.flatMap(TitleStatus.init(rawValue:)) {
                    var entry = d.titles[key] ?? TrackedTitle(
                        ref: MediaRef(tmdbId: s.tmdbId, type: type, title: s.title, posterPath: s.poster, backdropPath: nil, year: s.year),
                        imdbId: s.imdbId, status: nil, addedAt: Date()
                    )
                    entry.status = status
                    d.titles[key] = entry
                } else {
                    d.titles[key]?.status = nil
                }
                d.syncStatusAt[key] = s.at
            }
            d.syncDeletions = plan.deletions
            d.dismissedContinue = dismissed
        }
        return plan.changes
    }

    /// Eşitlemeyi tetikleyen özet: yerel değişiklik olunca değişir.
    var syncFingerprint: String {
        let progressAt = progress.values.map(\.updatedAt).max()?.timeIntervalSince1970 ?? 0
        let eventsAt = events.map(\.watchedAt).max()?.timeIntervalSince1970 ?? 0
        let statusesAt = syncStatusAt.values.max() ?? 0
        let dismissedAt = dismissedContinue.values.max()?.timeIntervalSince1970 ?? 0
        return "\(progress.count)|\(progressAt)|\(events.count)|\(eventsAt)|\(statusesAt)|\(syncDeletions.count)|\(dismissedContinue.count)|\(dismissedAt)|\(addons.count)|\(syncAddonRemovals.count)"
    }

    /// Dizinin bütün yayınlanmış bölümleri izlendiyse "Bitti".
    func refreshSeriesStatus(_ ref: MediaRef, aired: [EpisodeRef]) {
        guard ref.type == .tv, !aired.isEmpty else { return }
        let watched = watchedEpisodes(ref.tmdbId)
        guard aired.allSatisfy({ watched.contains($0) }), status(ref) != .DROPPED, status(ref) != .COMPLETED else { return }
        setStatus(ref, .COMPLETED)
    }

    func lastWatched(_ tvId: Int) -> Date? {
        events.filter { $0.type == .tv && $0.tmdbId == tvId }.map(\.watchedAt).max()
    }

    // MARK: Kaldığın yer

    func progress(_ ref: MediaRef, season: Int?, episode: Int?) -> PlaybackProgress? {
        progress[PlaybackProgress.key(ref.tmdbId, ref.type, season, episode)]
    }

    func saveProgress(_ ref: MediaRef, imdbId: String?, season: Int?, episode: Int?, positionMs: Int64, durationMs: Int64) {
        guard durationMs > 0 else { return }
        mutate { d in
            let item = PlaybackProgress(ref: ref, imdbId: imdbId, season: season, episode: episode, positionMs: positionMs, durationMs: durationMs, updatedAt: Date())
            d.progress[item.key] = item
        }
    }

    // MARK: İzlemeye devam et

    func dismissContinue(_ key: String) { mutate { $0.dismissedContinue[key] = Date() } }

    func undoDismissContinue(_ key: String) { mutate { $0.dismissedContinue[key] = nil } }

    /// Yarım kalanlar (son kayıt yarımdan yeniyse eskimiş sayılır).
    func resumeItems() -> [PlaybackProgress] {
        progress.values.filter { p in
            guard p.fraction > 0.02, p.fraction < 0.95 else { return false }
            let lastEvent = events.filter { $0.tmdbId == p.ref.tmdbId && $0.type == p.ref.type }.map(\.watchedAt).max()
            if let lastEvent, lastEvent >= p.updatedAt { return false }
            if let dismissed = dismissedContinue[p.ref.id], dismissed >= p.updatedAt { return false }
            return true
        }.sorted { $0.updatedAt > $1.updatedAt }
    }

    /// Son 30 günde bölümü izlenen diziler ("Bıraktım" hariç), en son izlenen önce.
    func recentSeries() -> [(MediaRef, Date)] {
        let since = Date().addingTimeInterval(-30 * 24 * 3600)
        var latest: [Int: Date] = [:]
        for e in events where e.type == .tv && e.watchedAt >= since {
            latest[e.tmdbId] = max(latest[e.tmdbId] ?? .distantPast, e.watchedAt)
        }
        return latest.compactMap { (entry: (key: Int, value: Date)) -> (MediaRef, Date)? in
            let id = entry.key
            let at = entry.value
            let key = "tv:\(id)"
            if titles[key]?.status == .DROPPED { return nil }
            if let dismissed = dismissedContinue[key], dismissed >= at { return nil }
            let ref = titles[key]?.ref ?? MediaRef(tmdbId: id, type: .tv, title: "", posterPath: nil, backdropPath: nil, year: nil)
            return (ref, at)
        }.sorted { $0.1 > $1.1 }
    }

    // MARK: Hatırlatıcılar

    /// Günü geçmemiş hatırlatıcılar, tarihe göre.
    var reminders: [Reminder] {
        let start = Calendar.current.startOfDay(for: Date())
        return reminderItems.filter { $0.date >= start }.sorted { $0.date < $1.date }
    }

    func hasReminder(_ id: String) -> Bool { reminderItems.contains { $0.id == id } }

    /// Varsa kaldırır, yoksa kurar (bildirim izni ilk seferde istenir). Kurulduysa true.
    @discardableResult
    func toggleReminder(_ reminder: Reminder) async -> Bool {
        if hasReminder(reminder.id) {
            ReminderScheduler.cancel(reminder)
            mutate { $0.reminders.removeAll { $0.id == reminder.id } }
            return false
        }
        _ = await ReminderScheduler.requestPermission()
        ReminderScheduler.schedule(reminder)
        let start = Calendar.current.startOfDay(for: Date())
        mutate { d in
            d.reminders.removeAll { $0.date < start }
            d.reminders.append(reminder)
        }
        return true
    }

    // MARK: Listeler


    @discardableResult
    func createList(name: String, rule: SmartRule?) -> UUID {
        let list = UserList(name: name.trimmingCharacters(in: .whitespacesAndNewlines), rule: rule)
        mutate { $0.lists.append(list) }
        return list.id
    }

    func updateList(_ id: UUID, name: String, rule: SmartRule?) {
        mutate { d in
            guard let i = d.lists.firstIndex(where: { $0.id == id }) else { return }
            d.lists[i].name = name.trimmingCharacters(in: .whitespacesAndNewlines)
            d.lists[i].rule = rule
        }
    }

    func deleteList(_ id: UUID) { mutate { $0.lists.removeAll { $0.id == id } } }

    func moveLists(from: IndexSet, to: Int) { mutate { $0.lists.move(fromOffsets: from, toOffset: to) } }

    func isInList(_ id: UUID, _ ref: MediaRef) -> Bool {
        lists.first { $0.id == id }?.items.contains { $0.ref.id == ref.id } ?? false
    }

    func toggleInList(_ id: UUID, _ ref: MediaRef) {
        mutate { d in
            guard let i = d.lists.firstIndex(where: { $0.id == id }), d.lists[i].rule == nil else { return }
            if let j = d.lists[i].items.firstIndex(where: { $0.ref.id == ref.id }) {
                d.lists[i].items.remove(at: j)
            } else {
                d.lists[i].items.insert(ListEntry(ref: ref, addedAt: Date()), at: 0)
            }
        }
    }

    func removeFromList(_ id: UUID, at offsets: IndexSet) {
        mutate { d in
            guard let i = d.lists.firstIndex(where: { $0.id == id }) else { return }
            d.lists[i].items.remove(atOffsets: offsets)
        }
    }

    // MARK: İlgilenmiyorum

    func isHidden(_ ref: MediaRef) -> Bool { hidden[ref.id] != nil }

    func setHidden(_ ref: MediaRef, _ hidden: Bool) { mutate { $0.hidden[ref.id] = hidden ? ref : nil } }

    var hiddenTitles: [MediaRef] { hidden.values.sorted { $0.title < $1.title } }

    /// Satır ve ızgaralarda gizlenenler çıkarılır.
    func visible(_ items: [MediaRef]) -> [MediaRef] {
        hidden.isEmpty ? items : items.filter { hidden[$0.id] == nil }
    }

    /// İzlenmiş ya da kütüphanede olan yapım (akıllı listede "bildiklerimi gizle").
    func isKnown(_ ref: MediaRef) -> Bool {
        titles[ref.id] != nil || events.contains { $0.tmdbId == ref.tmdbId && $0.type == ref.type }
    }

    // MARK: Kişi takibi

    var following: [FollowedPerson] { followingPeople.sorted { $0.name < $1.name } }

    func isFollowing(_ id: Int) -> Bool { followingPeople.contains { $0.id == id } }

    func toggleFollow(_ person: FollowedPerson) {
        mutate { d in
            if let i = d.following.firstIndex(where: { $0.id == person.id }) {
                d.following.remove(at: i)
            } else {
                d.following.append(person)
            }
        }
    }

    // MARK: Ana sayfa düzeni

    /// Kayıtlı sıra; sonradan eklenen satırlar varsayılan yerlerine girer (Sabitlenenler en üstte; 8.8).
    var homeRows: [HomeRow] { Self.homeRows(saved: homeOrder) }

    nonisolated static func homeRows(saved order: [String]) -> [HomeRow] {
        var rows = order.compactMap(HomeRow.init(rawValue:))
        guard !rows.isEmpty else { return HomeRow.allCases }
        for (index, row) in HomeRow.allCases.enumerated() where !rows.contains(row) {
            rows.insert(row, at: min(index, rows.count))
        }
        return rows
    }

    // MARK: Sabitlenenler (8.8)

    func isPinned(_ ref: MediaRef) -> Bool { pinned.contains { $0.id == ref.id } }

    /// Sabitler ya da kaldırır; yeni sabitlenen satırın başına.
    func togglePin(_ ref: MediaRef) {
        mutate { d in
            if let index = d.pinned.firstIndex(where: { $0.id == ref.id }) {
                d.pinned.remove(at: index)
            } else {
                d.pinned.insert(ref, at: 0)
            }
        }
    }

    func isHomeRowHidden(_ row: HomeRow) -> Bool { homeHidden.contains(row.rawValue) }

    func setHomeLayout(_ order: [HomeRow], hidden: Set<HomeRow>) {
        mutate { d in
            d.homeOrder = order.map(\.rawValue)
            d.homeHidden = hidden.map(\.rawValue).sorted()
        }
    }

    // MARK: İstatistik bilgisi

    func facts(_ key: String) -> TitleFacts? { facts[key] }

    func setFacts(_ key: String, _ facts: TitleFacts) { mutate { $0.facts[key] = facts } }

    // MARK: İçe aktarma (Trakt)

    /// İçe aktarılan izlemeler, durumlar ve listeler; aynı izleme (yapım, bölüm, gün) iki kez eklenmez.
    func applyImport(events: [WatchEvent], titles: [TrackedTitle], lists: [String: [MediaRef]]) -> (events: Int, titles: Int) {
        var addedEvents = 0
        var addedTitles = 0
        mutate { d in
            func dayKey(_ e: WatchEvent) -> String {
                "\(e.type.rawValue):\(e.tmdbId):\(e.season ?? 0):\(e.episode ?? 0):\(Int(e.watchedAt.timeIntervalSince1970 / 86400))"
            }
            var seen = Set(d.events.map(dayKey))
            for e in events where seen.insert(dayKey(e)).inserted {
                d.events.append(e)
                addedEvents += 1
            }
            for t in titles {
                d.syncStatusAt[t.ref.id] = Date().ms
                if var existing = d.titles[t.ref.id] {
                    if existing.status == nil, let status = t.status { existing.status = status }
                    existing.imdbId = existing.imdbId ?? t.imdbId
                    d.titles[t.ref.id] = existing
                } else {
                    d.titles[t.ref.id] = t
                    addedTitles += 1
                }
            }
            for (name, refs) in lists {
                var index = d.lists.firstIndex { $0.name == name && $0.rule == nil } ?? -1
                if index < 0 {
                    d.lists.append(UserList(name: name))
                    index = d.lists.count - 1
                }
                for ref in refs where !d.lists[index].items.contains(where: { $0.ref.id == ref.id }) {
                    d.lists[index].items.append(ListEntry(ref: ref, addedAt: Date()))
                }
            }
        }
        return (addedEvents, addedTitles)
    }

    // MARK: Eklentiler


    func addAddon(_ addon: InstalledAddon) {
        mutate { d in
            d.addons.removeAll { $0.manifestUrl == addon.manifestUrl }
            d.addons.append(addon)
            d.syncAddonAt[SyncAddons.key(addon.manifestUrl)] = Date().ms
        }
    }

    /// Kaldırma Wi-Fi eşitlemesiyle öbür cihazda da kaldırır.
    func removeAddon(_ addon: InstalledAddon) {
        mutate { d in
            d.addons.removeAll { $0.manifestUrl == addon.manifestUrl }
            let removal = SyncAddon(url: addon.manifestUrl, at: Date().ms, removed: true)
            d.syncAddonRemovals.removeAll { $0.key == removal.key }
            d.syncAddonRemovals.append(removal)
            d.syncAddonAt[removal.key] = nil
        }
    }

    /// Eşitlemede gelen eklentiler: yeni kaldırılanları siler; eklenecekleri döndürür (manifest ağdan alınır).
    func applyAddonSync(_ incoming: SyncDoc, local: SyncDoc) -> [SyncAddon] {
        let plan = SyncAddons.plan(local: local.addons, incoming: incoming.addons, now: Date().ms)
        let removeKeys = Set(plan.toRemove.map(\.key))
        if !removeKeys.isEmpty || Set(plan.removals) != Set(syncAddonRemovals) {
            mutate { d in
                d.addons.removeAll { removeKeys.contains(SyncAddons.key($0.manifestUrl)) }
                for key in removeKeys { d.syncAddonAt[key] = nil }
                d.syncAddonRemovals = plan.removals
            }
        }
        return plan.toAdd
    }

    func setAddonEnabled(_ addon: InstalledAddon, _ enabled: Bool) {
        mutate { d in
            if let i = d.addons.firstIndex(where: { $0.manifestUrl == addon.manifestUrl }) { d.addons[i].enabled = enabled }
        }
    }

    func moveAddons(from: IndexSet, to: Int) { mutate { $0.addons.move(fromOffsets: from, toOffset: to) } }

    // MARK: Yedek aktarımı

    /// Android yedeğinden gelenleri birleştirir (var olanlar korunur, yeni gelenler eklenir).
    func merge(_ imported: AppData) {
        mutate { d in
            for (key, title) in imported.titles where d.titles[key] == nil { d.titles[key] = title }
            let existing = Set(d.events.map { "\($0.type.rawValue):\($0.tmdbId):\($0.season ?? 0):\($0.episode ?? 0):\(Int($0.watchedAt.timeIntervalSince1970))" })
            d.events += imported.events.filter {
                !existing.contains("\($0.type.rawValue):\($0.tmdbId):\($0.season ?? 0):\($0.episode ?? 0):\(Int($0.watchedAt.timeIntervalSince1970))")
            }
            for (key, p) in imported.progress where (d.progress[key]?.updatedAt ?? .distantPast) < p.updatedAt { d.progress[key] = p }
            for addon in imported.addons where !d.addons.contains(where: { $0.manifestUrl == addon.manifestUrl }) { d.addons.append(addon) }
            for list in imported.lists where !d.lists.contains(where: { $0.id == list.id }) { d.lists.append(list) }
            for (key, ref) in imported.hidden where d.hidden[key] == nil { d.hidden[key] = ref }
            for person in imported.following where !d.following.contains(where: { $0.id == person.id }) { d.following.append(person) }
            for (key, facts) in imported.facts where d.facts[key] == nil { d.facts[key] = facts }
        }
    }
}
