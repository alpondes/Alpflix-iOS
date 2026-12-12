import AVFoundation
import MediaPlayer
import UIKit

/// Kilit ekranı, Denetim Merkezi, kulaklık/Apple Watch ve Mac'teki medya tuşları (Aşama 2):
/// `MPNowPlayingInfoCenter` (başlık, bölüm kodu, afiş, süre, konum, hız) ve `MPRemoteCommandCenter`
/// (oynat/duraklat, ±10 sn, konuma sarma, sonraki bölüm). Oynatıcı kapanınca bilgi temizlenir.
@MainActor
final class NowPlayingCenter {
    static let shared = NowPlayingCenter()

    private weak var model: PlayerModel?
    private var tokens: [(MPRemoteCommand, Any)] = []
    private var artworkFor: URL?
    private var artwork: MPMediaItemArtwork?
    private var lastPublish = Date.distantPast
    private var lastPlaying: Bool?
    private var lastLength: Int64 = -1
    private var lastKey: String?

    private init() {}

    /// Oynatıcı açıldı: komutlar bağlanır.
    func attach(_ model: PlayerModel) {
        detach()
        self.model = model
        try? AVAudioSession.sharedInstance().setActive(true)
        let center = MPRemoteCommandCenter.shared()
        center.skipForwardCommand.preferredIntervals = [10]
        center.skipBackwardCommand.preferredIntervals = [10]
        add(center.playCommand) { m, _ in
            if !m.player.isPlaying { m.togglePlay() }
        }
        add(center.pauseCommand) { m, _ in
            if m.player.isPlaying { m.togglePlay() }
        }
        add(center.togglePlayPauseCommand) { m, _ in m.togglePlay() }
        add(center.skipForwardCommand) { m, _ in m.jump(seconds: 10) }
        add(center.skipBackwardCommand) { m, _ in m.jump(seconds: -10) }
        add(center.changePlaybackPositionCommand) { m, event in
            if let e = event as? MPChangePlaybackPositionCommandEvent { m.seek(toMs: Int64(e.positionTime * 1000)) }
        }
        add(center.nextTrackCommand) { m, _ in
            guard m.next != nil else { return }
            m.cancelCountdown()
            Task { await m.playNext() }
        }
        UIApplication.shared.beginReceivingRemoteControlEvents()
        update(force: true)
    }

    /// Oynatıcı kapandı: komutlar çözülür, bilgi silinir.
    func detach() {
        for (command, token) in tokens { command.removeTarget(token) }
        tokens = []
        model = nil
        artwork = nil
        artworkFor = nil
        lastPlaying = nil
        lastLength = -1
        lastKey = nil
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        MPNowPlayingInfoCenter.default().playbackState = .stopped
        UIApplication.shared.endReceivingRemoteControlEvents()
    }

    /// Oynatıcının her yoklamasında çağrılır; değişiklik yoksa 5 sn'de bir yazar (sistem konumu hızla tahmin eder).
    func update(force: Bool = false) {
        guard let m = model else { return }
        let key = "\(m.request.ref.id)|\(m.request.season ?? 0)|\(m.request.episode ?? 0)"
        let changed = force || m.playing != lastPlaying || m.lengthMs != lastLength || key != lastKey
        guard changed || Date().timeIntervalSince(lastPublish) >= 5 else { return }
        lastPublish = Date()
        lastPlaying = m.playing
        lastLength = m.lengthMs
        if key != lastKey {
            lastKey = key
            loadArtwork(TMDBImage.poster(m.request.ref.posterPath))
        }
        MPRemoteCommandCenter.shared().nextTrackCommand.isEnabled = m.next != nil

        var info: [String: Any] = [:]
        if let s = m.request.season, let e = m.request.episode {
            let code = episodeCode(s, e)
            info[MPMediaItemPropertyTitle] = [code, m.request.episodeTitle].compactMap { $0 }.joined(separator: " · ")
            info[MPMediaItemPropertyArtist] = m.request.ref.title
            info[MPMediaItemPropertyAlbumTitle] = m.request.ref.title
        } else {
            info[MPMediaItemPropertyTitle] = m.request.ref.title
            if let year = m.request.ref.year { info[MPMediaItemPropertyArtist] = String(year) }
        }
        info[MPNowPlayingInfoPropertyMediaType] = MPNowPlayingInfoMediaType.video.rawValue
        if m.lengthMs > 0 { info[MPMediaItemPropertyPlaybackDuration] = Double(m.lengthMs) / 1000 }
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = Double(max(0, m.timeMs)) / 1000
        info[MPNowPlayingInfoPropertyPlaybackRate] = m.playing ? Double(m.rate) : 0
        info[MPNowPlayingInfoPropertyDefaultPlaybackRate] = 1.0
        if let artwork { info[MPMediaItemPropertyArtwork] = artwork }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        MPNowPlayingInfoCenter.default().playbackState = m.playing ? .playing : .paused
    }

    private func add(_ command: MPRemoteCommand, _ action: @escaping @MainActor (PlayerModel, MPRemoteCommandEvent) -> Void) {
        command.isEnabled = true
        let token = command.addTarget { [weak self] event in
            // Komutlar ana iş parçacığında gelir.
            MainActor.assumeIsolated {
                guard let m = self?.model else { return .commandFailed }
                action(m, event)
                self?.update(force: true)
                return .success
            }
        }
        tokens.append((command, token))
    }

    private func loadArtwork(_ url: URL?) {
        artwork = nil
        artworkFor = url
        guard let url else { return }
        Task {
            guard let data = try? await HTTP.data(url, timeout: 15), let image = UIImage(data: data) else { return }
            guard self.artworkFor == url else { return }
            self.artwork = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
            self.update(force: true)
        }
    }
}
