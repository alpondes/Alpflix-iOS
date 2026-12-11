import CoreGraphics
import Foundation

/// Görüntü ölçeği (Aşama 8.3): Sığdır (VLC'nin varsayılanı, siyah bant), Doldur (ekranı kaplar, kenarlar
/// kırpılır), Uzat (ekranı kaplar, oran bozulur). VLC görüntüyü alana sığdırarak çizer; ölçek bunun üstüne
/// uygulanır, iki parmakla yakınlaştırmayla çarpılır. Kalıcı ayar.
enum VideoScale: String, CaseIterable, Identifiable {
    case fit, fill, stretch
    var id: String { rawValue }

    /// Sığdırılmış görüntüye uygulanacak yatay ve dikey çarpan.
    func factors(video: CGSize, view: CGSize) -> CGSize {
        guard self != .fit, video.width > 0, video.height > 0, view.width > 0, view.height > 0 else { return CGSize(width: 1, height: 1) }
        let fit = min(view.width / video.width, view.height / video.height)
        let fitted = CGSize(width: video.width * fit, height: video.height * fit)
        let x = view.width / fitted.width
        let y = view.height / fitted.height
        switch self {
        case .fit: return CGSize(width: 1, height: 1)
        case .fill:
            let s = max(x, y)
            return CGSize(width: s, height: s)
        case .stretch: return CGSize(width: x, height: y)
        }
    }

    static var saved: VideoScale {
        get { UserDefaults.standard.string(forKey: SettingsKeys.videoScale).flatMap(VideoScale.init(rawValue:)) ?? .fit }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: SettingsKeys.videoScale) }
    }
}
