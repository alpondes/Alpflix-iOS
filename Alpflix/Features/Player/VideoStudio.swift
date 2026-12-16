import Foundation

/// Görüntü stüdyosu ön ayarları (Android `VideoPreset` ile aynı adlar).
enum VideoPreset: String, Codable, CaseIterable, Identifiable {
    case natural, cinema, vivid, yesilcam, night, sharp, custom
    var id: String { rawValue }
}

/// Görüntü stüdyosu ayarları (klasik görüntü işleme; yapay zekâ yok). Android'deki `VideoLook`un VLC
/// karşılığı: parlaklık, kontrast ve doygunluk VLC'nin adjust filtresiyle oynarken değişir; keskinlik
/// ve film greni VLC'nin sharpen/grain filtreleri, yükleme başında kurulur (değişince oynatıcı konumu
/// koruyarak yeniden açar). Sıcaklık yok: VLCKit 3'te renk sıcaklığı filtresi yok.
/// Aralıklar: keskinlik ve gren 0...1, parlaklık/kontrast -0.5...0.5, doygunluk -1...1.
struct VideoLook: Codable, Equatable {
    var preset: VideoPreset = .natural
    var sharpen: Double = 0
    var brightness: Double = 0
    var contrast: Double = 0
    var saturation: Double = 0
    var grain: Double = 0

    var isNeutral: Bool {
        sharpen == 0 && brightness == 0 && contrast == 0 && saturation == 0 && grain == 0
    }

    /// Sınırlar içine çekilmiş, iki basamağa yuvarlanmış kopya.
    func clamped() -> VideoLook {
        func fit(_ v: Double, _ lo: Double, _ hi: Double) -> Double { (min(hi, max(lo, v)) * 100).rounded() / 100 }
        var l = self
        l.sharpen = fit(sharpen, 0, 1)
        l.brightness = fit(brightness, -0.5, 0.5)
        l.contrast = fit(contrast, -0.5, 0.5)
        l.saturation = fit(saturation, -1, 1)
        l.grain = fit(grain, 0, 1)
        return l
    }

    /// Adjust filtresi gerekiyor mu (parlaklık, kontrast, doygunluk).
    var needsAdjust: Bool {
        let l = clamped()
        return l.brightness != 0 || l.contrast != 0 || l.saturation != 0
    }

    /// VLC adjust değerleri; VLC'de hepsinin varsayılanı 1 (parlaklık/kontrast 0...2, doygunluk 0...3).
    var vlcBrightness: Float { Float(1 + clamped().brightness) }
    var vlcContrast: Float { Float(1 + clamped().contrast) }
    var vlcSaturation: Float { Float(1 + clamped().saturation) }

    /// Yükleme seçenekleri: keskinlik (sharpen-sigma 0...2) ve film greni (grain-variance 0...10).
    var mediaOptions: [String] {
        let l = clamped()
        var filters: [String] = []
        var options: [String] = []
        if l.sharpen > 0 {
            filters.append("sharpen")
            options.append(":sharpen-sigma=" + Self.number(l.sharpen * 1.2))
        }
        if l.grain > 0 {
            filters.append("grain")
            options.append(":grain-variance=" + Self.number(l.grain * 4))
        }
        guard !filters.isEmpty else { return [] }
        return [":video-filter=" + filters.joined(separator: ":")] + options
    }

    /// Nokta ayraçlı, iki basamaklı sayı (VLC seçenekleri yerel ayardan bağımsız).
    static func number(_ value: Double) -> String { String(format: "%.2f", value) }

    // MARK: Cihaz desteği (3.28.2)

    /// Keskinlik ve gren (yüklemede kurulan VLC filtreleri) bu cihazda kullanılabilir mi. Mac'te ("Designed for
    /// iPad") VLC bu filtrelerle açılırken uygulama çöktüğü için kapalı.
    static var filtersAvailable: Bool { !Platform.isMac }

    /// Ayarla açılan video bir kez oynamadan uygulama kapandıysa (çöktüyse) stüdyo bu cihazda kapatılır.
    static func isBroken(_ defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: SettingsKeys.videoLookBroken)
    }

    /// Oynatıcı açılırken: önceki açılış ayarla oynamadan bittiyse stüdyoyu kapatır.
    static func checkPreviousLaunch(_ defaults: UserDefaults = .standard) {
        guard defaults.bool(forKey: SettingsKeys.videoLookArmed) else { return }
        defaults.set(false, forKey: SettingsKeys.videoLookArmed)
        defaults.set(true, forKey: SettingsKeys.videoLookBroken)
    }

    /// Stüdyoyu bu cihazda yeniden açar (kullanıcı "Yeniden dene" dediğinde).
    static func clearBroken(_ defaults: UserDefaults = .standard) {
        defaults.set(false, forKey: SettingsKeys.videoLookBroken)
        defaults.set(false, forKey: SettingsKeys.videoLookArmed)
    }

    // MARK: Kayıt (bütün içeriklerde geçerli tek ayar)

    static func load(_ defaults: UserDefaults = .standard) -> VideoLook {
        guard let data = defaults.data(forKey: SettingsKeys.videoLook),
              let look = try? JSONDecoder().decode(VideoLook.self, from: data) else { return VideoLook() }
        return look.clamped()
    }

    func save(_ defaults: UserDefaults = .standard) {
        if isNeutral {
            defaults.removeObject(forKey: SettingsKeys.videoLook)
        } else if let data = try? JSONEncoder().encode(self) {
            defaults.set(data, forKey: SettingsKeys.videoLook)
        }
    }
}

enum VideoLooks {
    /// Ön ayarlar Android'deki değerlerle aynı; sıcaklık iPhone'da olmadığından Gece ön ayarı
    /// sıcaklık yerine hafif karartma, yumuşak kontrast ve az doygunlukla yapılır.
    static func preset(_ preset: VideoPreset) -> VideoLook {
        switch preset {
        case .natural: return VideoLook()
        case .cinema: return VideoLook(preset: preset, sharpen: 0.2, contrast: 0.12, saturation: -0.1, grain: 0.15)
        case .vivid: return VideoLook(preset: preset, sharpen: 0.35, contrast: 0.15, saturation: 0.25)
        case .yesilcam: return VideoLook(preset: preset, contrast: 0.08, saturation: -0.45, grain: 0.35)
        case .night: return VideoLook(preset: preset, brightness: -0.08, contrast: -0.06, saturation: -0.15)
        case .sharp: return VideoLook(preset: preset, sharpen: 0.7)
        case .custom: return VideoLook(preset: preset)
        }
    }
}
