import Foundation
import MobileVLCKit
import SwiftUI

/// "Oynatma bilgisi" paneli: oynayan dosyanın teknik özeti.
struct PlaybackInfo: Equatable {
    var width: Int?
    var height: Int?
    var fps: Double?
    var videoCodec: String?
    var audioCodec: String?
    var audioChannels: Int?
    var audioRate: Int?
    var downloadKbps: Int?
    var displayed: Int = 0
    var lost: Int = 0
}

struct TrackChoice: Identifiable, Hashable {
    let id: Int32
    let name: String
}

/// VLC tabanlı oynatıcı (MKV, HEVC, gömülü altyazı). Durum yarım saniyede bir okunur; kaldığın yer
/// 10 saniyede bir kaydedilir, %90'da izlendi sayılır.
@MainActor
@Observable
/// `ObservableObject` yalnız `@StateObject`'in tek seferlik (gecikmeli) oluşturması için; izleme @Observable ile.
final class PlayerModel: ObservableObject {
    let player = VLCMediaPlayer()

    private(set) var request: PlayRequest
    var playing = false
    var buffering = true
    var failed = false
    var ended = false
    var timeMs: Int64 = 0
    /// Art arda ±10 sn basışları için son hedef ve zamanı.
    @ObservationIgnored private var jumpTarget: Int64 = 0
    @ObservationIgnored private var lastJumpAt = Date.distantPast
    /// VLC'ye şu an uygulanmış hız (sarma sırasında kısa süre 1x; bkz. `restoreRate`).
    @ObservationIgnored private var appliedRate: Float = 1
    @ObservationIgnored private var rateTask: Task<Void, Never>?
    /// Art arda ±10 sn basışlarının beklettiği sarma (ses bu sürede eski yerinden sürer; 3.39).
    @ObservationIgnored private var jumpTask: Task<Void, Never>?
    /// Uzak MKV'nin belleğe indirilen akışı; yoksa VLC adresi kendisi açar.
    @ObservationIgnored private var stream: HistoryStream?
    /// Bu adreste akış çalışmadı: VLC adresi doğrudan açar.
    @ObservationIgnored private var directOnly = false
    /// Çözülen sesin payı ve son hız değişimi (VLC'nin kayma bildirimiyle düzeltilir).
    @ObservationIgnored private var lead = AudioLead()
    /// Hızlıyken kullanılan pay: 1x'ten çıkarken alınır, dönene kadar değişmez.
    @ObservationIgnored private var activeLead = AudioLead().ms
    @ObservationIgnored private var lastRateChange: (from: Float, to: Float, used: Int, at: Date)?
    var lengthMs: Int64 = 0
    var audioTracks: [TrackChoice] = []
    var subtitleTracks: [TrackChoice] = []
    var currentAudio: Int32 = -1
    var currentSubtitle: Int32 = -1
    var externalSubtitles: [AddonSubtitle] = []
    /// Eklentilerin altyazı sonuçları (menüde durum satırı); nil: aranıyor.
    var subtitleResults: [SubtitleResult]?
    var rate: Float = 1
    var next: (season: Int, episode: Int)?
    var resolvingNext = false
    /// Şu an içinde bulunulan atlanabilir parça (giriş, özet, jenerik).
    var skip: SkipSegment?
    /// Bölüm bitti, sıradaki bölüme geri sayım (sn).
    var countdown: Int?
    /// Altyazı gecikmesi (ms; pozitif: altyazı geç gelir).
    private(set) var subtitleDelayMs: Int = 0
    /// Basılı tutunca geçici 2x.
    private(set) var boosting = false
    /// Duraklatınca gösterilen oyuncular (bölümde önce konuklar).
    var cast: [TMDBCastMember] = []
    /// Bölüm konukları (oyuncu listesinde "Konuk"; 7.9).
    var guestIds: Set<Int> = []
    /// Ses gecikmesi (ms; pozitif: ses geç gelir).
    private(set) var audioDelayMs: Int = 0
    /// Gece modu (konuşmalar öne çıkar, bas kısılır); kalıcı ayar.
    private(set) var nightMode = UserDefaults.standard.bool(forKey: SettingsKeys.nightMode)
    /// Görüntü stüdyosu (7.16); kalıcı ayar, bütün içeriklerde geçerli.
    private(set) var look = VideoLook.load()
    /// Oynayan medyanın kurulu keskinlik/gren seçenekleri; farklıysa "Şimdi uygula" görünür.
    private(set) var loadedLookOptions: [String] = []
    /// Görüntü stüdyosu bu cihazda kapalı (ayarla açılan video oynamadan uygulama kapanmıştı; 3.28.2).
    private(set) var lookBroken = VideoLook.isBroken()
    /// Parlaklık/kontrast/doygunluk video oynamaya başlayınca kurulur (açılışta değil; 3.28.2).
    private var adjustPending = false
    /// Bu açılış çökme korumasına yazıldı; video oynayınca silinir.
    private var lookArmed = false
    /// Dokunmadan art arda bölümler oynadı: sıradaki başlamadan sorulur.
    var stillWatching = false
    /// Videonun piksel boyutu (görüntü ölçeği için; 8.3).
    var videoSize: CGSize = .zero
    /// Açıksa oynatma bilgisi.
    var info: PlaybackInfo?

    /// Kullanıcı dokunmadan kendiliğinden başlayan bölüm sayısı.
    private var autoEpisodes = 0
    private var lastReadBytes: Int32 = 0
    private var lastReadAt = Date.distantPast

    private var segments: [SkipSegment] = []
    private var dismissedSkips: Set<SkipKind> = []
    private var countdownTask: Task<Void, Never>?

    @ObservationIgnored private weak var store: LibraryStore?
    private var timer: Timer?
    private var lastSaveAt = Date.distantPast
    private var watchedRecorded = false
    private var autoSubtitleDone = false
    /// Bu dizide hatırlanan ses/altyazı dili (8.2) ve bu bölümde uygulandı mı.
    private var trackMemory: TrackChoiceMemory?
    private var memoryApplied = false
    /// Zamanın ilerlemediği art arda yoklama sayısı (takılma göstergesi için).
    private var stallTicks = 0
    private var addedSubtitles: Set<String> = []
    /// Eklenen altyazı dosyaları (görüntü ayarıyla yeniden açılışta tekrar eklenir).
    private var slaveFiles: [URL] = []
    /// Yeniden açılıştan sonra geri seçilecek ses ve altyazı izleri.
    private var pendingTracks: (audio: Int32, subtitle: Int32)?

    init(request: PlayRequest) {
        self.request = request
    }

    func start(store: LibraryStore) {
        self.store = store
        // Çökme koruması (3.28.2): önceki açılış görüntü stüdyosu ayarıyla oynamadan bittiyse stüdyo kapanır.
        VideoLook.checkPreviousLaunch()
        lookBroken = VideoLook.isBroken()
        if let extra = UserDefaults.standard.object(forKey: SettingsKeys.audioLead) as? Int { lead = AudioLead(extraMs: extra) }
        SyncLogger.shared.handler = { [weak self] message in self?.handleSync(message) }
        VLCLibrary.shared().loggers = [SyncLogger.shared]
        load(request)
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        // Kilit ekranı, Denetim Merkezi ve medya tuşları (Aşama 2).
        NowPlayingCenter.shared.attach(self)
    }

    func stop() {
        // Kullanıcı kapattı (çökmedi): koruma kalkar.
        if lookArmed { disarmLook() }
        countdownTask?.cancel()
        rateTask?.cancel()
        jumpTask?.cancel()
        saveProgress(force: true)
        timer?.invalidate()
        timer = nil
        VLCLibrary.shared().loggers = nil
        SyncLogger.shared.handler = nil
        // Önce akış: VLC durmak için süren okumayı bekler.
        stream?.loader.cancel()
        player.stop()
        NowPlayingCenter.shared.detach()
    }

    private func load(_ request: PlayRequest) {
        self.request = request
        directOnly = false
        failed = false
        ended = false
        buffering = true
        timeMs = 0
        stallTicks = 0
        watchedRecorded = false
        autoSubtitleDone = false
        memoryApplied = false
        trackMemory = request.ref.type == .tv ? TrackMemory.load(request.ref.tmdbId) : nil
        addedSubtitles = []
        externalSubtitles = []
        subtitleResults = nil
        audioTracks = []
        subtitleTracks = []
        next = nil
        segments = []
        dismissedSkips = []
        skip = nil
        countdownTask?.cancel()
        countdown = nil
        subtitleDelayMs = 0
        cast = []
        stillWatching = false
        applySubtitleStyle()
        slaveFiles = []
        pendingTracks = nil
        player.media = makeMedia(startMs: request.startMs)
        applyNightEqualizer()
        adjustPending = true
        armLook()
        startPlayer(atMs: request.startMs)
        Task { await loadExtras(request) }
    }

    /// Eklenti altyazıları ve (dizide) sıradaki bölüm.
    private func loadExtras(_ request: PlayRequest) async {
        guard let store else { return }
        Task { await loadCast(request) }
        let preferred = UserDefaults.standard.string(forKey: SettingsKeys.subtitleLanguage) ?? "tr"
        if request.url.isFileURL {
            // İndirilen yapım: altyazılar cihazda.
            externalSubtitles = request.localSubtitles
            subtitleResults = []
        } else {
            let id = AddonClient.stremioId(imdb: request.imdbId, season: request.season, episode: request.episode)
            // Dosyanın parmak izi: eklentiler bu sürüme ait (kaymayan) altyazıyı öne alır.
            let fingerprint = await VideoHash.fingerprint(request.url)
            guard self.request == request else { return }
            async let addonResults = AddonClient.allSubtitles(store.addons, type: request.ref.type.addonType, id: id, filename: request.filename, fingerprint: fingerprint)
            async let wyzie = WyzieClient.search(imdb: request.imdbId, season: request.season, episode: request.episode, preferred: preferred)
            var results = await addonResults
            let extra = await wyzie
            if let extra { results.append(extra) }
            guard self.request == request else { return }
            subtitleResults = results
            let subs = results.flatMap(\.items)
            externalSubtitles = subs.sorted { Self.matches($0.lang, preferred) && !Self.matches($1.lang, preferred) }
        }
        let found = await SkipSegments.load(request)
        if self.request == request { segments = found }
        if let s = request.season, let e = request.episode,
           let detail = try? await TMDBClient.shared.detail(.tv, request.ref.tmdbId) {
            let aired = NextEpisode.aired(seasons: detail.regularSeasons, last: detail.lastEpisodeToAir)
            if let n = aired.first(where: { $0 > EpisodeRef(season: s, episode: e) }) { next = (n.season, n.episode) }
        }
    }

    static func matches(_ language: String?, _ preferred: String) -> Bool {
        guard let lang = language?.lowercased() else { return false }
        if preferred == "tr" { return lang.hasPrefix("tr") || lang.contains("turk") || lang.contains("türk") }
        return lang.hasPrefix(preferred)
    }

    private func tick() {
        let state = player.state
        playing = player.isPlaying
        // VLCKit oynarken de durumu "buffering" bildirebiliyor; gösterge zamanın ilerleyip
        // ilerlemediğine bakar: başta zaman 0 iken ya da 1 sn'den uzun takılmada görünür.
        let newTime = Int64(player.time.intValue)
        let advancing = newTime != timeMs
        SyncLogger.write("TICK state=\(state.rawValue) playing=\(playing) time=\(newTime) len=\(player.media?.length.intValue ?? -1) buffering=\(buffering) jump=\(jumpTask != nil) stream=\(stream != nil) fail=\(stream?.loader.failed ?? false)")
        let loading = state != .paused && state != .stopped && state != .ended && state != .error
        if advancing || !loading { stallTicks = 0 } else { stallTicks += 1 }
        let waiting = loading && !advancing && (newTime <= 0 || stallTicks >= 2)
        if waiting != buffering { buffering = waiting }
        // Akış açılamadı (sunucu aralıklı indirmeyi desteklemiyor): aynı yerden adresle açılır.
        if let stream, !directOnly, stream.loader.failed {
            directOnly = true
            reopen(atMs: max(timeMs, request.startMs))
            return
        }
        if state == .error { failed = true }
        if state == .ended && !ended {
            ended = true
            startCountdown()
        }
        // Bekleyen sarma varken arayüz hedefi gösterir.
        if jumpTask == nil { timeMs = newTime }
        if playing, let current = player.audio?.volume, current >= 0, current != volume { player.audio?.volume = volume }
        // Görüntü stüdyosu: renk ayarı video oynayınca kurulur; birkaç saniye sorunsuz oynayınca koruma kalkar.
        if adjustPending && newTime > 0 {
            adjustPending = false
            applyAdjust()
        }
        if lookArmed && !adjustPending && newTime > 3_000 { disarmLook() }
        lengthMs = Int64(player.media?.length.intValue ?? 0)
        let size = player.videoSize
        if size != videoSize { videoSize = size }
        refreshTracks()
        restorePendingTracks()
        applyTrackMemory()
        autoSelectSubtitle()
        if info != nil { refreshInfo() }
        saveProgress(force: false)
        if lengthMs > 0 {
            let threshold = min(Int64(Double(lengthMs) * 0.9), SkipSegments.creditsStart(segments, duration: lengthMs) ?? lengthMs)
            if timeMs >= threshold { recordWatched() }
        }
        let active = SkipSegments.active(segments, position: timeMs, duration: lengthMs)
        let shown = active.flatMap { dismissedSkips.contains($0.kind) ? nil : $0 }
        if shown != skip { skip = shown }
        NowPlayingCenter.shared.update()
    }

    /// Parçayı atla: jenerik/önizlemede sıradaki bölüm varsa ona geçilir, yoksa parçanın sonuna.
    func skipSegment() {
        guard let skip else { return }
        dismissedSkips.insert(skip.kind)
        self.skip = nil
        if (skip.kind == .credits || skip.kind == .preview) && next != nil {
            Task { await playNext() }
            return
        }
        seek(toMs: min(skip.end(lengthMs), max(lengthMs - 500, 0)))
    }

    /// Bölüm bitti: ayar açıksa 5 sn geri sayımla sıradaki bölüm.
    private func startCountdown() {
        let auto = UserDefaults.standard.object(forKey: SettingsKeys.autoPlayNext) as? Bool ?? true
        guard auto, next != nil, request.isEpisode else { return }
        countdownTask?.cancel()
        countdownTask = Task { [weak self] in
            for remaining in stride(from: 5, through: 1, by: -1) {
                guard let self, !Task.isCancelled else { return }
                self.countdown = remaining
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
            guard let self, !Task.isCancelled else { return }
            self.countdown = nil
            let limit = UserDefaults.standard.object(forKey: SettingsKeys.stillWatchingEpisodes) as? Int ?? 3
            if limit > 0 && self.autoEpisodes >= limit {
                self.stillWatching = true
                return
            }
            self.autoEpisodes += 1
            await self.playNext()
        }
    }

    func cancelCountdown() {
        countdownTask?.cancel()
        countdown = nil
    }

    private func refreshTracks() {
        let audio = Self.choices(player.audioTrackIndexes, player.audioTrackNames)
        if audio != audioTracks { audioTracks = audio }
        let subs = Self.choices(player.videoSubTitlesIndexes, player.videoSubTitlesNames)
        if subs != subtitleTracks { subtitleTracks = subs }
        currentAudio = player.currentAudioTrackIndex
        currentSubtitle = player.currentVideoSubTitleIndex
    }

    private static func choices(_ indexes: [Any], _ names: [Any]) -> [TrackChoice] {
        zip(indexes, names).compactMap { (index, name) -> TrackChoice? in
            guard let number = index as? NSNumber else { return nil }
            let id = number.int32Value
            return TrackChoice(id: id, name: (name as? String) ?? "\(id)")
        }
    }

    /// Videoda tercih edilen dilde altyazı yoksa eklentiden gelen ilk uygun altyazı açılır (bir kez).
    private func autoSelectSubtitle() {
        guard !autoSubtitleDone, playing, !externalSubtitles.isEmpty else { return }
        // Hatırlanan dil gömülü izlerde yoksa eklenti altyazısından (8.2).
        if let key = trackMemory?.subtitle, key != TrackMemory.off, !key.hasPrefix("name:") {
            autoSubtitleDone = true
            if let match = externalSubtitles.first(where: { TrackMemory.languageKey($0.lang) == key }) { selectExternal(match, byUser: false) }
            return
        }
        let preferred = UserDefaults.standard.string(forKey: SettingsKeys.subtitleLanguage) ?? "tr"
        autoSubtitleDone = true
        guard preferred != "none" else { return }
        if subtitleTracks.contains(where: { $0.id >= 0 && Self.matches($0.name, preferred) }) { return }
        if let match = externalSubtitles.first(where: { Self.matches($0.lang, preferred) }) { selectExternal(match, byUser: false) }
    }

    /// Dizinin önceki bölümlerinde seçilen ses ve altyazı dili, izler belirince bir kez seçilir (8.2).
    private func applyTrackMemory() {
        guard !memoryApplied, pendingTracks == nil, playing, !audioTracks.isEmpty else { return }
        memoryApplied = true
        guard let memory = trackMemory else { return }
        if let key = memory.audio, let track = TrackMemory.track(for: key, in: audioTracks), track.id != currentAudio {
            player.currentAudioTrackIndex = track.id
        }
        guard let key = memory.subtitle else { return }
        if key == TrackMemory.off {
            autoSubtitleDone = true
            if currentSubtitle >= 0 { player.currentVideoSubTitleIndex = -1 }
        } else if let track = TrackMemory.track(for: key, in: subtitleTracks) {
            autoSubtitleDone = true
            if track.id != currentSubtitle { player.currentVideoSubTitleIndex = track.id }
        }
    }

    /// Kullanıcının seçimi dizi için hatırlanır (filmde yok).
    private func rememberTracks(_ change: (inout TrackChoiceMemory) -> Void) {
        guard request.ref.type == .tv else { return }
        TrackMemory.remember(request.ref.tmdbId, change: change)
        trackMemory = TrackMemory.load(request.ref.tmdbId)
    }

    // MARK: Denetimler

    /// Kullanıcı ekrana dokundu: "Hâlâ izliyor musun?" sayacı sıfırlanır.
    func noteInteraction() {
        autoEpisodes = 0
    }

    /// "Hâlâ izliyor musun?" → Devam.
    func continueWatching() {
        stillWatching = false
        noteInteraction()
        Task { await playNext() }
    }

    func togglePlay() {
        noteInteraction()
        if player.isPlaying {
            player.pause()
        } else if stream != nil, player.state == .ended {
            // Biten akış yeniden açılamaz: baştan yeni akışla oynar.
            ended = false
            reopen(atMs: 0)
        } else {
            player.play()
        }
    }

    func seek(toMs ms: Int64) {
        noteInteraction()
        jumpTask?.cancel()
        jumpTask = nil
        let target = max(0, lengthMs > 0 ? min(ms, lengthMs) : ms)
        // Arayüz hemen yeni konumu gösterir (sarma çubuğu geri sıçramaz).
        timeMs = target
        // VLC hızlıyken sarınca sesi uzun süre keser: 1x'te sarılır, oynayınca hıza dönülür.
        let settle = wantedRate > 1 || rateTask != nil
        if wantedRate > 1 { applyRate(1) }
        lastRateChange = nil
        player.time = VLCTime(int: Int32(clamping: target))
        if settle { restoreRate(afterMs: target, timeout: 4) }
    }

    /// ±N sn: art arda basışlar birikir (her basış bir önceki hedefin üstüne eklenir), oynatma durmaz (3.33).
    /// İlk basış hemen sarar; peşinden gelenler tek sarmada birleşir, ses her basışta kesilmez (3.39).
    func jump(seconds: Int64) {
        let now = Date()
        let burst = now.timeIntervalSince(lastJumpAt) < 1.2
        let base = burst ? jumpTarget : timeMs
        lastJumpAt = now
        jumpTarget = max(0, base + seconds * 1000)
        if lengthMs > 0 { jumpTarget = min(jumpTarget, lengthMs) }
        guard burst else {
            seek(toMs: jumpTarget)
            return
        }
        noteInteraction()
        timeMs = jumpTarget
        jumpTask?.cancel()
        jumpTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled, let self else { return }
            self.seek(toMs: self.jumpTarget)
        }
    }

    func setRate(_ value: Float) {
        rate = value
        changeRate()
    }

    /// Kullanıcının istediği hız (basılı tutunca en az 2x).
    private var wantedRate: Float { boosting ? max(2, rate) : rate }

    /// Hız düğmesi ya da basılı tutma: hemen uygulanır; sarma sürüyorsa sarma bitince.
    private func changeRate() {
        if rateTask == nil { applyRate(wantedRate) }
    }

    /// Hızı ses kesilmeden değiştirir: ses saati aynı anda kaydırılır (`SmoothPlayback`).
    private func applyRate(_ target: Float) {
        guard target != appliedRate else { return }
        if appliedRate <= 1 { activeLead = lead.ms }
        lastRateChange = (appliedRate, target, activeLead, Date())
        for value in SmoothPlayback.rates(from: appliedRate, to: target) {
            player.rate = value
            player.currentAudioPlaybackDelay = SmoothPlayback.audioDelayMs(user: audioDelayMs, rate: value, lead: activeLead) * 1000
        }
        appliedRate = target
    }

    /// VLC hız değişince sesin kaydığını bildirdiyse pay düzeltilir; sonraki geçişler kesilmez.
    private func handleSync(_ message: SyncMessage) {
        switch message {
        case .delay(let ms):
            lead.delayMs = ms
        case .drift(let ms):
            guard let change = lastRateChange, Date().timeIntervalSince(change.at) < 1.5 else { return }
            lastRateChange = nil
            lead.learn(driftMs: ms, from: change.from, to: change.to, used: change.used)
            UserDefaults.standard.set(lead.extraMs, forKey: SettingsKeys.audioLead)
        }
    }

    /// Yeni medya 1x'te başlar, oynayınca seçili hıza geçer.
    private func startPlayer(atMs start: Int64) {
        rateTask?.cancel()
        rateTask = nil
        appliedRate = 1
        lastRateChange = nil
        lead.delayMs = SmoothPlayback.cachingMs
        player.rate = 1
        player.play()
        player.currentAudioPlaybackDelay = audioDelayMs * 1000
        if wantedRate != 1 { restoreRate(afterMs: start, timeout: 60) }
    }

    /// Sarma ya da açılıştan sonra oynatma hedefin yanında ilerlemeye başlayınca istenen hız geri verilir
    /// (duraklatılmışken beklenir).
    private func restoreRate(afterMs target: Int64, timeout: TimeInterval) {
        rateTask?.cancel()
        rateTask = Task { [weak self] in
            var deadline = Date().addingTimeInterval(timeout)
            var last: Int64 = -1
            var moves = 0
            while moves < 2 && Date() < deadline {
                try? await Task.sleep(for: .milliseconds(100))
                guard !Task.isCancelled, let self else { return }
                if self.player.state == .paused { deadline = Date().addingTimeInterval(timeout) }
                let now = Int64(self.player.time.intValue)
                if now > 0 && now != last && abs(now - target) < 5_000 { moves += 1 }
                last = now
            }
            guard !Task.isCancelled, let self else { return }
            self.rateTask = nil
            self.applyRate(self.wantedRate)
        }
    }

    func selectAudio(_ id: Int32) {
        player.currentAudioTrackIndex = id
        if let track = audioTracks.first(where: { $0.id == id }), id >= 0 {
            let key = TrackMemory.memoryKey(track.name)
            rememberTracks { $0.audio = key }
        }
    }

    func setSubtitleDelay(_ ms: Int) {
        subtitleDelayMs = max(-10_000, min(10_000, ms))
        player.currentVideoSubTitleDelay = subtitleDelayMs * 1000
    }

    /// Ses gecikmesi (±3 sn, 50 ms adım); VLC mikrosaniye ister.
    func setAudioDelay(_ ms: Int) {
        audioDelayMs = max(-3_000, min(3_000, ms))
        player.currentAudioPlaybackDelay = SmoothPlayback.audioDelayMs(user: audioDelayMs, rate: appliedRate, lead: activeLead) * 1000
    }

    /// Oynayan adres için VLC medyası: önbellek, gece modu sıkıştırıcısı, görüntü stüdyosu filtreleri.
    private func makeMedia(startMs: Int64) -> VLCMedia {
        // Eski akış önce bırakılır: VLC medya değişirken süren okumayı bekler.
        stream?.loader.cancel()
        stream = nil
        if !directOnly, HistoryStream.supports(url: request.url, filename: request.filename) {
            let size = SmoothPlayback.history(mac: Platform.isMac)
            stream = HistoryStream(loader: HistoryLoader(url: request.url, back: size.back, ahead: size.ahead))
        }
        let media = stream.map { VLCMedia(stream: $0) } ?? VLCMedia(url: request.url)
        for option in SmoothPlayback.mediaOptions(mac: Platform.isMac, history: stream != nil) { media.addOption(option) }
        // Gece modu: VLC'nin sıkıştırıcısı (modül yoksa VLC filtreyi atlayıp oynatmaya devam eder).
        if nightMode {
            media.addOption(":audio-filter=compressor")
            media.addOption(":compressor-threshold=-24")
            media.addOption(":compressor-ratio=4")
            media.addOption(":compressor-makeup-gain=9")
        }
        // Görüntü stüdyosu: keskinlik ve gren (modül yoksa VLC filtreyi atlar; Mac'te ve kapalıysa yok).
        loadedLookOptions = lookOptions
        for option in loadedLookOptions { media.addOption(option) }
        if startMs > 0 { media.addOption(":start-time=\(startMs / 1000)") }
        return media
    }

    // MARK: Görüntü stüdyosu (7.16)

    /// Ayar kaydedilir; parlaklık/kontrast/doygunluk hemen, keskinlik ve gren "Şimdi uygula" ya da sıradaki açılışta.
    func setLook(_ value: VideoLook) {
        look = value.clamped()
        look.save()
        if !adjustPending { applyAdjust() }
    }

    /// Keskinlik ya da gren oynayan medyada kurulu olandan farklı.
    var lookNeedsReload: Bool { lookOptions != loadedLookOptions }

    /// Bu cihazda kurulacak keskinlik/gren seçenekleri.
    private var lookOptions: [String] {
        VideoLook.filtersAvailable && !lookBroken ? look.mediaOptions : []
    }

    /// Stüdyoyu bu cihazda yeniden açar (kapatılmışsa).
    func retryLook() {
        VideoLook.clearBroken()
        lookBroken = false
    }

    /// Ayarla açılan video oynamadan uygulama kapanırsa bir sonraki açılışta stüdyo kapanır.
    private func armLook() {
        guard !lookBroken, look.needsAdjust || !loadedLookOptions.isEmpty else { return }
        lookArmed = true
        UserDefaults.standard.set(true, forKey: SettingsKeys.videoLookArmed)
    }

    private func disarmLook() {
        lookArmed = false
        UserDefaults.standard.set(false, forKey: SettingsKeys.videoLookArmed)
    }

    /// VLC'nin adjust filtresi (VLCKit 3.6 `adjustFilter`); nötrse ya da stüdyo kapalıysa kapalı.
    private func applyAdjust() {
        let filter = player.adjustFilter
        guard look.needsAdjust, !lookBroken else {
            if filter.isEnabled { filter.isEnabled = false }
            return
        }
        filter.isEnabled = true
        filter.brightness.value = NSNumber(value: look.vlcBrightness)
        filter.contrast.value = NSNumber(value: look.vlcContrast)
        filter.saturation.value = NSNumber(value: look.vlcSaturation)
    }

    /// Keskinlik/gren filtreleri yalnız yüklemede kurulur: aynı konumdan yeniden açılır; ses ve altyazı
    /// seçimi, eklenen altyazı dosyaları ve gecikmeler korunur.
    func applyLookNow() {
        guard lookNeedsReload else { return }
        reopen(atMs: max(0, timeMs - 1_000))
    }

    /// Aynı videoyu verilen konumdan yeniden açar; seçimler korunur.
    private func reopen(atMs position: Int64) {
        let slaves = slaveFiles
        if !audioTracks.isEmpty { pendingTracks = (currentAudio, currentSubtitle) }
        buffering = true
        stallTicks = 0
        player.media = makeMedia(startMs: position)
        applyNightEqualizer()
        adjustPending = true
        armLook()
        startPlayer(atMs: position)
        player.currentVideoSubTitleDelay = subtitleDelayMs * 1000
        for url in slaves { _ = player.addPlaybackSlave(url, type: .subtitle, enforce: false) }
    }

    /// Yeniden açılıştan sonra izler belirince eski seçim geri verilir (bir kez).
    private func restorePendingTracks() {
        guard let pending = pendingTracks, playing, !audioTracks.isEmpty else { return }
        pendingTracks = nil
        if pending.audio >= 0, audioTracks.contains(where: { $0.id == pending.audio }) { player.currentAudioTrackIndex = pending.audio }
        if subtitleTracks.contains(where: { $0.id == pending.subtitle }) { player.currentVideoSubTitleIndex = pending.subtitle }
    }

    /// Gece modu: ekolayzer hemen, sıkıştırıcı sıradaki yüklemede (VLC filtresi oynatma başında kurulur).
    func setNightMode(_ on: Bool) {
        nightMode = on
        UserDefaults.standard.set(on, forKey: SettingsKeys.nightMode)
        applyNightEqualizer()
    }

    /// Konuşma bandı (1–6 kHz) öne, bas geri; kapalıysa ekolayzer yok.
    private func applyNightEqualizer() {
        guard nightMode else {
            player.equalizer = nil
            return
        }
        let equalizer = VLCAudioEqualizer()
        equalizer.preAmplification = 4
        for band in equalizer.bands {
            band.amplification = Self.nightGain(frequency: band.frequency)
        }
        player.equalizer = equalizer
    }

    static func nightGain(frequency: Float) -> Float {
        switch frequency {
        case ..<100: return -8
        case ..<250: return -4
        case ..<800: return 0
        case ..<2_000: return 2
        case ..<7_000: return 5
        default: return 1
        }
    }

    /// Oynatma bilgisi panelini aç/kapat.
    func setInfoVisible(_ visible: Bool) {
        lastReadBytes = player.media?.statistics.readBytes ?? 0
        lastReadAt = Date()
        info = visible ? PlaybackInfo() : nil
        if visible { refreshInfo() }
    }

    private func refreshInfo() {
        guard let media = player.media else { return }
        var next = info ?? PlaybackInfo()
        let size = player.videoSize
        if size.width > 0 { next.width = Int(size.width); next.height = Int(size.height) }
        for case let track as [String: Any] in media.tracksInformation {
            let type = track[VLCMediaTracksInformationType] as? String
            let fourcc = (track[VLCMediaTracksInformationCodec] as? NSNumber)?.uint32Value
            if type == VLCMediaTracksInformationTypeVideo {
                if let fourcc { next.videoCodec = VLCMedia.codecName(forFourCC: fourcc, trackType: VLCMediaTracksInformationTypeVideo) }
                let rate = (track[VLCMediaTracksInformationFrameRate] as? NSNumber)?.doubleValue ?? 0
                let denominator = (track[VLCMediaTracksInformationFrameRateDenominator] as? NSNumber)?.doubleValue ?? 0
                if rate > 0 && denominator > 0 { next.fps = rate / denominator }
            } else if type == VLCMediaTracksInformationTypeAudio, next.audioCodec == nil {
                if let fourcc { next.audioCodec = VLCMedia.codecName(forFourCC: fourcc, trackType: VLCMediaTracksInformationTypeAudio) }
                next.audioChannels = (track[VLCMediaTracksInformationAudioChannelsNumber] as? NSNumber)?.intValue
                next.audioRate = (track[VLCMediaTracksInformationAudioRate] as? NSNumber)?.intValue
            }
        }
        let stats = media.statistics
        next.displayed = Int(stats.displayedPictures)
        next.lost = Int(stats.lostPictures)
        let elapsed = Date().timeIntervalSince(lastReadAt)
        if elapsed >= 1 {
            // readBytes 32 bit: 2 GB'ta başa sarar; o anki ölçüm atlanır.
            let delta = Int64(stats.readBytes) - Int64(lastReadBytes)
            if delta >= 0 { next.downloadKbps = Int(Double(delta) * 8 / 1000 / elapsed) }
            lastReadBytes = stats.readBytes
            lastReadAt = Date()
        }
        if next != info { info = next }
    }

    func setBoost(_ on: Bool) {
        guard on != boosting else { return }
        boosting = on
        changeRate()
    }

    /// VLC ses düzeyi (0–200; 100 üstü yükseltme).
    /// Ses düzeyi (VLC %0–200). Saklanır ve izlenir (arayüz kaydırıcısı anında güncellenir); ses çıkışı hazır olunca
    /// VLC'ye uygulanır (açılışta VLC ses düzeyini henüz bildirmeyebilir).
    var volume: Int32 = 100 {
        didSet {
            volume = max(0, min(200, volume))
            player.audio?.volume = volume
        }
    }

    /// Ayarlar'daki altyazı boyutu, rengi ve kalınlığı (VLC metin çizicisi; oynatma başlamadan).
    private func applySubtitleStyle() {
        let defaults = UserDefaults.standard
        let size = defaults.object(forKey: SettingsKeys.subtitleSize) as? Int ?? SubtitleStyle.defaultSize
        let color = defaults.object(forKey: SettingsKeys.subtitleColor) as? Int ?? SubtitleStyle.defaultColor
        let bold = defaults.bool(forKey: SettingsKeys.subtitleBold)
        perform("setTextRendererFontSize:", NSNumber(value: size))
        perform("setTextRendererFontColor:", NSNumber(value: color))
        perform("setTextRendererFontForceBold:", NSNumber(value: bold))
    }

    private func perform(_ name: String, _ value: NSNumber) {
        let selector = NSSelectorFromString(name)
        if player.responds(to: selector) { _ = player.perform(selector, with: value) }
    }

    private func loadCast(_ request: PlayRequest) async {
        var found: [TMDBCastMember] = []
        var guests = Set<Int>()
        if let s = request.season, let e = request.episode {
            if let people = try? await TMDBClient.shared.episodeCast(request.ref.tmdbId, season: s, episode: e) {
                found = people.cast
                guests = people.guests
            }
        } else {
            found = (try? await TMDBClient.shared.detail(request.ref.type, request.ref.tmdbId).credits?.cast) ?? []
        }
        guard self.request == request else { return }
        cast = Array(found.prefix(12))
        guestIds = guests
    }

    func selectSubtitle(_ id: Int32) {
        autoSubtitleDone = true
        player.currentVideoSubTitleIndex = id
        if id < 0 {
            rememberTracks { $0.subtitle = TrackMemory.off }
        } else if let track = subtitleTracks.first(where: { $0.id == id }) {
            let key = TrackMemory.memoryKey(track.name)
            rememberTracks { $0.subtitle = key }
        }
    }

    func selectExternal(_ subtitle: AddonSubtitle, byUser: Bool = true) {
        autoSubtitleDone = true
        if byUser, let key = TrackMemory.languageKey(subtitle.lang) { rememberTracks { $0.subtitle = key } }
        guard let url = URL(string: subtitle.url), !addedSubtitles.contains(subtitle.url) else { return }
        addedSubtitles.insert(subtitle.url)
        Task {
            // Uzak adres önce cihaza .srt/.vtt olarak indirilir; indirilemezse adres doğrudan verilir.
            let directory = FileManager.default.temporaryDirectory.appendingPathComponent("altyazi", isDirectory: true)
            let local = await SubtitleFiles.save(url, in: directory, name: UUID().uuidString) ?? url
            _ = player.addPlaybackSlave(local, type: .subtitle, enforce: true)
            if local.isFileURL { slaveFiles.append(local) }
        }
    }

    // MARK: Kayıt

    private func saveProgress(force: Bool) {
        guard let store, lengthMs > 0, timeMs > 0, !watchedRecorded else { return }
        guard force || Date().timeIntervalSince(lastSaveAt) >= 10 else { return }
        lastSaveAt = Date()
        store.saveProgress(request.ref, imdbId: request.imdbId, season: request.season, episode: request.episode, positionMs: timeMs, durationMs: lengthMs)
    }

    private func recordWatched() {
        guard !watchedRecorded, let store else { return }
        watchedRecorded = true
        store.setWatched(request.ref, season: request.season, episode: request.episode, watched: true, imdbId: request.imdbId)
    }

    // MARK: Sıradaki bölüm

    /// Sıradaki bölümün kaynağı: aynı sürüm grubu (bingeGroup) önce, yoksa en iyi sıradaki kaynak.
    func playNext() async {
        guard let next, let store else { return }
        // Sıradaki bölüm indirildiyse internetsiz, dosyadan.
        if let local = DownloadStore.shared.playRequest(ref: request.ref, season: next.season, episode: next.episode, startMs: 0) {
            if !watchedRecorded { recordWatched() }
            player.stop()
            load(local)
            return
        }
        resolvingNext = true
        defer { resolvingNext = false }
        let id = AddonClient.stremioId(imdb: request.imdbId, season: next.season, episode: next.episode)
        let candidates = await AddonClient.allStreams(store.addons, type: "series", id: id).filter { $0.playableURL != nil }
        let pick = candidates.first { request.bingeGroup != nil && $0.stream.behaviorHints?.bingeGroup == request.bingeGroup } ?? candidates.first
        guard let pick, let url = pick.playableURL else {
            failed = true
            return
        }
        if !watchedRecorded { recordWatched() }
        player.stop()
        load(PlayRequest(
            ref: request.ref,
            imdbId: request.imdbId,
            season: next.season,
            episode: next.episode,
            episodeTitle: nil,
            url: url,
            bingeGroup: pick.stream.behaviorHints?.bingeGroup,
            startMs: 0,
            filename: pick.stream.behaviorHints?.filename
        ))
    }
}
