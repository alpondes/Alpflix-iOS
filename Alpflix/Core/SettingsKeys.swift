import Foundation

/// Bütün UserDefaults / @AppStorage anahtarları tek yerde (Aşama 4). "local_" ile başlayanlar cihaza özeldir
/// (yedeğe ve eşitlemeye girmez). Değerler değişmez: eski kurulumlardaki ayarlar aynen okunur.
enum SettingsKeys {
    static let tmdbToken = "tmdb_token"
    static let subtitleLanguage = "subtitle_language"
    static let autoPlayNext = "auto_play_next"
    static let nightMode = "night_mode"
    /// Görüntü stüdyosu (`VideoLook`, JSON).
    static let videoLook = "video_look"
    /// Görüntü stüdyosu ayarıyla açılan video henüz oynamadı (çökme koruması; 3.28.2).
    static let videoLookArmed = "local_video_look_armed"
    /// Görüntü stüdyosu bu cihazda oynatıcıyı kapattı: ayar uygulanmaz (3.28.2).
    static let videoLookBroken = "local_video_look_broken"
    /// Hız değişiminde öğrenilen ses payı (ms; `AudioLead`, cihaza özel).
    static let audioLead = "local_audio_lead"
    /// Dizi başına ses/altyazı dili (8.2; `TrackChoiceMemory`, JSON).
    static let trackMemory = "track_memory"
    /// Görüntü ölçeği (8.3; `VideoScale`).
    static let videoScale = "video_scale"
    /// Takvim görünümü (8.5; `CalendarMode`).
    static let calendarMode = "calendar_mode"
    /// Eklenti uyarıları (8.10; adres özeti → son denemeler).
    static let addonHealth = "addon_health"
    /// Yeni bölüm bildirimi saati (8.11; gece yarısından dakika).
    static let episodeAlertMinutes = "episode_alert_minutes"
    static let stillWatchingEpisodes = "still_watching_episodes"
    static let episodeAlerts = "episode_alerts"
    static let wyzieKey = "local_wyzie_key"
    static let subtitleSize = "subtitle_size"
    static let subtitleColor = "subtitle_color"
    static let subtitleBold = "subtitle_bold"
    static let traktClientId = "local_trakt_client_id"
    static let traktUser = "trakt_user"
    static let downloadQuality = "download_quality"
    static let englishTitles = "english_titles"
    static let profiles = "profiles_v1"
    static let activeProfile = "profile_active"
    static let syncCode = "local_sync_code"
    static let syncDevice = "local_sync_device"
    static let syncLast = "sync_last"
    static let syncPeerPrefix = "sync_peer_"
    /// iCloud eşitlemesi (3.40): açık mı, son eşitleme, profil başına son yüklenen parmak izi.
    static let cloudSync = "local_cloud_sync"
    static let cloudSyncLast = "local_cloud_sync_last"
    static let cloudSyncUploaded = "local_cloud_sync_fp_"
    static let episodeAlertsRefreshed = "episode_alerts_refreshed"
    static let sourceRules = "source_rules"
    static let sourceAutoPick = "source_auto_pick"
    static let externalPlayer = "external_player"
    static let finishedSeriesShown = "finished_series_shown"
    static let achievementsSeen = "achievements_seen"
    static let expeditions = "galaxy_expeditions"
}
