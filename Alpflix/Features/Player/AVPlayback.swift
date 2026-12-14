import AVKit
import SwiftUI

/// Sistem oynatıcısının (AVPlayer) açabildiği kaynaklar (Aşama 3): MP4/MOV/M4V dosyaları ve HLS akışları.
/// Bunlarda resim içinde resim (PiP) ve AirPlay çalışır; MKV ve diğerleri VLC'de kalır.
enum AVCompat {
    static let extensions: Set<String> = ["mp4", "m4v", "mov", "m3u8"]

    static func canPlay(_ request: PlayRequest) -> Bool {
        // Dosya adı biliniyorsa o belirler (debrid adresleri çoğu zaman dosya adını taşımaz).
        if let name = request.filename, !name.isEmpty {
            return extensions.contains((name as NSString).pathExtension.lowercased())
        }
        let path = request.url.path.lowercased()
        return extensions.contains((path as NSString).pathExtension) || path.contains(".m3u8")
    }
}

extension PlayRequest {
    /// Aynı istek, başka bir konumdan başlayarak (AVPlayer'dan VLC'ye geçiş).
    func starting(at ms: Int64) -> PlayRequest {
        var copy = PlayRequest(ref: ref, imdbId: imdbId, season: season, episode: episode, episodeTitle: episodeTitle,
                               url: url, bingeGroup: bingeGroup, startMs: ms, filename: filename)
        copy.localSubtitles = localSubtitles
        return copy
    }
}

/// Oynatıcı seçimi: uygun kaynakta AVPlayer (PiP, AirPlay), değilse ya da kullanıcı isterse VLC.
struct PlaybackScreen: View {
    let request: PlayRequest
    @State private var vlcRequest: PlayRequest?

    var body: some View {
        Group {
            if let vlcRequest {
                PlayerView(request: vlcRequest)
            } else if AVCompat.canPlay(request) {
                AVPlaybackView(request: request) { ms in vlcRequest = request.starting(at: ms) }
            } else {
                PlayerView(request: request)
            }
        }
        // Dizi bitiş kartı oynatıcının üstüne açılmasın (7.7).
        .onAppear { SeriesFinishWatcher.shared.playbackActive = true }
        .onDisappear { SeriesFinishWatcher.shared.playbackActive = false }
    }
}

/// AVPlayer yolu: kaldığın yer 10 sn'de bir kaydedilir, %90'da (ya da jeneriğin başında) izlendi sayılır, giriş/özet/
/// jenerik atlanabilir. Now Playing bilgisini AVPlayerViewController kendisi yazar.
@MainActor
@Observable
/// `ObservableObject` yalnız `@StateObject`'in tek seferlik (gecikmeli) oluşturması için; izleme @Observable ile.
final class AVPlaybackModel: ObservableObject {
    let player: AVPlayer
    let request: PlayRequest
    var skip: SkipSegment?
    private(set) var timeMs: Int64 = 0

    @ObservationIgnored private weak var store: LibraryStore?
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var segments: [SkipSegment] = []
    private var dismissedSkips: Set<SkipKind> = []
    private var lastSaveAt = Date.distantPast
    private var watchedRecorded = false
    private var started = false

    init(request: PlayRequest) {
        self.request = request
        self.player = AVPlayer(url: request.url)
        player.allowsExternalPlayback = true
    }

    var lengthMs: Int64 {
        guard let duration = player.currentItem?.duration, duration.isNumeric else { return 0 }
        let seconds = duration.seconds
        return seconds.isFinite && seconds > 0 ? Int64(seconds * 1000) : 0
    }

    func start(store: LibraryStore) {
        guard !started else { return }
        started = true
        self.store = store
        if request.startMs > 0 {
            player.seek(to: CMTime(value: request.startMs, timescale: 1000), toleranceBefore: .zero, toleranceAfter: .zero)
        }
        player.play()
        timeObserver = player.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 2), queue: .main) { [weak self] time in
            MainActor.assumeIsolated { self?.tick(time) }
        }
        endObserver = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: player.currentItem, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.recordWatched() }
        }
        let request = self.request
        Task { [weak self] in
            let found = await SkipSegments.load(request)
            self?.segments = found
        }
    }

    /// Kapanış ya da VLC'ye geçiş: son konum kaydedilir. Birden çok çağrılabilir.
    func stop() {
        guard started else { return }
        started = false
        saveProgress(force: true)
        if let timeObserver { player.removeTimeObserver(timeObserver) }
        timeObserver = nil
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        endObserver = nil
        player.pause()
    }

    func skipSegment() {
        guard let skip else { return }
        dismissedSkips.insert(skip.kind)
        self.skip = nil
        let target = min(skip.end(lengthMs), max(lengthMs - 500, 0))
        player.seek(to: CMTime(value: target, timescale: 1000))
    }

    private func tick(_ time: CMTime) {
        guard time.isNumeric else { return }
        timeMs = Int64(max(0, time.seconds) * 1000)
        let length = lengthMs
        saveProgress(force: false)
        if length > 0 {
            let threshold = min(Int64(Double(length) * 0.9), SkipSegments.creditsStart(segments, duration: length) ?? length)
            if timeMs >= threshold { recordWatched() }
        }
        let active = SkipSegments.active(segments, position: timeMs, duration: length)
        let shown = active.flatMap { dismissedSkips.contains($0.kind) ? nil : $0 }
        if shown != skip { skip = shown }
    }

    private func saveProgress(force: Bool) {
        let length = lengthMs
        guard let store, length > 0, timeMs > 0, !watchedRecorded else { return }
        guard force || Date().timeIntervalSince(lastSaveAt) >= 10 else { return }
        lastSaveAt = Date()
        store.saveProgress(request.ref, imdbId: request.imdbId, season: request.season, episode: request.episode, positionMs: timeMs, durationMs: length)
    }

    private func recordWatched() {
        guard !watchedRecorded, let store else { return }
        watchedRecorded = true
        store.setWatched(request.ref, season: request.season, episode: request.episode, watched: true, imdbId: request.imdbId)
    }
}

/// Sistem oynatıcı denetimi: PiP (uygulamadan çıkınca kendiliğinden), AirPlay düğmesi, hız, ses/altyazı izleri.
struct AVPlayerControllerView: UIViewControllerRepresentable {
    let player: AVPlayer

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        controller.player = player
        controller.allowsPictureInPicturePlayback = true
        controller.canStartPictureInPictureAutomaticallyFromInline = true
        controller.updatesNowPlayingInfoCenter = true
        controller.delegate = context.coordinator
        controller.view.backgroundColor = .black
        return controller
    }

    func updateUIViewController(_ controller: AVPlayerViewController, context: Context) {}

    final class Coordinator: NSObject, AVPlayerViewControllerDelegate {
        /// PiP'ten dönünce oynatıcı ekranı zaten açık: yalnız onay verilir.
        func playerViewController(_ playerViewController: AVPlayerViewController,
                                  restoreUserInterfaceForPictureInPictureStopWithCompletionHandler completionHandler: @escaping (Bool) -> Void) {
            completionHandler(true)
        }
    }
}

/// AVPlayer ile tam ekran oynatma. Üstte kapat ve "VLC ile aç" (harici altyazı, gece modu gibi VLC özellikleri için),
/// altta atlama düğmesi.
struct AVPlaybackView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(LibraryStore.self) private var store
    @StateObject private var model: AVPlaybackModel
    @State private var externalError: String?
    let onOpenInVLC: (Int64) -> Void

    init(request: PlayRequest, onOpenInVLC: @escaping (Int64) -> Void) {
        _model = StateObject(wrappedValue: AVPlaybackModel(request: request))
        self.onOpenInVLC = onOpenInVLC
    }

    var body: some View {
        ZStack {
            AVPlayerControllerView(player: model.player)
                .ignoresSafeArea()
            VStack {
                HStack(spacing: 10) {
                    Button {
                        model.stop()
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: Theme.s(15), weight: .semibold))
                            .foregroundStyle(Theme.text)
                            .frame(width: 40, height: 40)
                            .glassCapsule()
                    }
                    .accessibilityLabel(L.playerClose)
                    Button {
                        let ms = model.timeMs
                        model.stop()
                        onOpenInVLC(ms)
                    } label: {
                        Label(L.openInVLC, systemImage: "slider.horizontal.3")
                            .font(Theme.body(14).weight(.semibold))
                            .foregroundStyle(Theme.text)
                            .padding(.horizontal, 14)
                            .frame(height: 40)
                            .glassCapsule()
                    }
                    if !model.request.url.isFileURL {
                        ExternalPlayerMenu(stream: model.request.url, opened: {
                            model.stop()
                            dismiss()
                        }, failed: { externalError = $0 }) {
                            Image(systemName: "arrow.up.forward.app")
                                .font(.system(size: Theme.s(15), weight: .semibold))
                                .foregroundStyle(Theme.text)
                                .frame(width: 40, height: 40)
                                .glassCapsule()
                        }
                        .accessibilityLabel(L.openExternal)
                    }
                }
                .padding(.top, 8)
                Spacer()
                if let skip = model.skip {
                    HStack {
                        Spacer()
                        Button { model.skipSegment() } label: {
                            Label(skip.kind.label, systemImage: "forward.fill")
                                .font(Theme.body(16).weight(.semibold))
                                .padding(.horizontal, 18)
                                .padding(.vertical, 11)
                                .background(Theme.surface.opacity(0.92), in: Capsule())
                                .foregroundStyle(Theme.text)
                        }
                    }
                    .padding(.horizontal, 28)
                    .padding(.bottom, 96)
                }
            }
        }
        .background(Color.black.ignoresSafeArea())
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            if !Platform.isMac { AppDelegate.setOrientation(.landscape) }
            model.start(store: store)
        }
        .onDisappear {
            model.stop()
            UIApplication.shared.isIdleTimerDisabled = false
            if !Platform.isMac { AppDelegate.setOrientation(.all) }
        }
        .alert(externalError ?? "", isPresented: Binding(get: { externalError != nil }, set: { if !$0 { externalError = nil } })) {
            Button(L.ok, role: .cancel) {}
        }
    }
}
