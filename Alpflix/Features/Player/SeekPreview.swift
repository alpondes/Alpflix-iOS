import AVFoundation
import MobileVLCKit
import UIKit

/// Sarma çubuğunda kare önizleme (Android `SeekPreview`, Aşama 7.3): sürüklenen saniyenin karesi o anda alınır.
/// Kareler 5 sn'lik dilimlerle önbellekte; bir kare alınırken yalnız en son istenen dilim sıraya girer.
/// MP4/MOV/M4V (yerel ya da http) AVAssetImageGenerator ile, indirilmiş diğer dosyalar (MKV…) VLC ile.
/// HLS ve uzak MKV'de kapalı. Kare alınamazsa sessizce devre dışı kalır.
enum SeekPreviewPlan {
    static let bucketMs: Int64 = 5_000
    static let size = CGSize(width: 320, height: 180)

    enum Source: Equatable { case avFoundation, vlc, none }

    static func bucket(_ ms: Int64) -> Int64 { max(0, ms) / bucketMs }

    /// Dilimin ortası değil başı alınır (Android ile aynı).
    static func bucketStartMs(_ bucket: Int64) -> Int64 { bucket * bucketMs }

    static func source(url: URL, filename: String?) -> Source {
        let name = (filename?.isEmpty == false ? filename! : url.lastPathComponent).lowercased()
        let ext = (name as NSString).pathExtension
        if ext == "m3u8" || url.path.lowercased().hasSuffix(".m3u8") { return .none }
        if ["mp4", "m4v", "mov"].contains(ext) { return url.isFileURL || url.scheme?.hasPrefix("http") == true ? .avFoundation : .none }
        return url.isFileURL ? .vlc : .none
    }
}

@MainActor @Observable
final class SeekPreview {
    private(set) var image: UIImage?

    @ObservationIgnored let url: URL
    @ObservationIgnored private let source: SeekPreviewPlan.Source
    @ObservationIgnored private var cache: [Int64: UIImage] = [:]
    @ObservationIgnored private var order: [Int64] = []
    @ObservationIgnored private var wanted: Int64?
    @ObservationIgnored private var busy = false
    @ObservationIgnored private var failures = 0
    @ObservationIgnored private var generator: AVAssetImageGenerator?
    @ObservationIgnored private let grabber = VLCFrameGrabber()

    init(url: URL, filename: String?) {
        self.url = url
        self.source = SeekPreviewPlan.source(url: url, filename: filename)
    }

    var isAvailable: Bool { source != .none && failures < 3 }

    /// Sürüklenen konum değişince çağrılır; kare hazır olunca `image` güncellenir.
    func request(ms: Int64, lengthMs: Int64) {
        guard isAvailable, lengthMs > 0 else { return }
        let bucket = SeekPreviewPlan.bucket(ms)
        if let hit = cache[bucket] {
            image = hit
            wanted = nil
            return
        }
        wanted = bucket
        guard !busy else { return }
        busy = true
        Task { await drain(lengthMs: lengthMs) }
    }

    /// Sürükleme bitince önizleme gizlenir.
    func clear() {
        wanted = nil
        image = nil
    }

    private func drain(lengthMs: Int64) async {
        while let bucket = wanted, isAvailable {
            wanted = nil
            if let frame = await fetch(bucket, lengthMs: lengthMs) {
                failures = 0
                remember(bucket, frame)
                if wanted == nil { image = frame }
            } else {
                failures += 1
            }
        }
        busy = false
    }

    private func remember(_ bucket: Int64, _ frame: UIImage) {
        cache[bucket] = frame
        order.append(bucket)
        if order.count > 48 { cache[order.removeFirst()] = nil }
    }

    private func fetch(_ bucket: Int64, lengthMs: Int64) async -> UIImage? {
        let ms = min(SeekPreviewPlan.bucketStartMs(bucket), max(lengthMs - 1_000, 0))
        switch source {
        case .avFoundation:
            let generator = self.generator ?? makeGenerator()
            guard let frame = try? await generator.image(at: CMTime(value: ms, timescale: 1000)).image else { return nil }
            return UIImage(cgImage: frame)
        case .vlc:
            let position = Float(Double(ms) / Double(lengthMs))
            guard let frame = await grabber.grab(url: url, position: position) else { return nil }
            return UIImage(cgImage: frame)
        case .none:
            return nil
        }
    }

    private func makeGenerator() -> AVAssetImageGenerator {
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = SeekPreviewPlan.size
        let tolerance = CMTime(value: 2, timescale: 1)
        generator.requestedTimeToleranceBefore = tolerance
        generator.requestedTimeToleranceAfter = tolerance
        self.generator = generator
        return generator
    }
}

/// VLC ile tek kare (MKV gibi AVFoundation'ın açamadığı indirilmiş dosyalar).
private final class VLCFrameGrabber: NSObject, VLCMediaThumbnailerDelegate, @unchecked Sendable {
    private var continuation: CheckedContinuation<CGImage?, Never>?
    private var thumbnailer: VLCMediaThumbnailer?

    @MainActor
    func grab(url: URL, position: Float) async -> CGImage? {
        await withCheckedContinuation { continuation in
            self.continuation = continuation
            let thumbnailer = VLCMediaThumbnailer(media: VLCMedia(url: url), andDelegate: self)
            thumbnailer.thumbnailWidth = SeekPreviewPlan.size.width
            thumbnailer.thumbnailHeight = SeekPreviewPlan.size.height
            thumbnailer.snapshotPosition = position
            self.thumbnailer = thumbnailer
            thumbnailer.fetchThumbnail()
        }
    }

    func mediaThumbnailerDidTimeOut(_ mediaThumbnailer: VLCMediaThumbnailer) { finish(nil) }

    func mediaThumbnailer(_ mediaThumbnailer: VLCMediaThumbnailer, didFinishThumbnail thumbnail: CGImage) {
        finish(thumbnail)
    }

    private func finish(_ image: CGImage?) {
        DispatchQueue.main.async {
            self.continuation?.resume(returning: image)
            self.continuation = nil
            self.thumbnailer = nil
        }
    }
}
