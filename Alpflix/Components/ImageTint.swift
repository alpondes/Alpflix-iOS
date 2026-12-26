import SwiftUI
import UIKit

/// Görselin baskın rengi (3.37, "premium" dokunuşlar): afiş yer tutucusu ve yapım sayfasının ortam ışığı afişten renk alır.
/// Hesap: görsel 1×1'e küçültülür (ortalama renk), soluk kalmasın diye doygunluk ve parlaklık sınırlanır. Sonuçlar bellekte ve
/// küçük bir kalıcı tabloda (yol → renk; en çok 1500) tutulur; görsel bir kez yüklendiyse sonraki açılışta yer tutucu doğru renkte.
@MainActor
enum ImageTint {
    private static let key = "local_image_tints"
    private static var table: [String: UInt32] = (UserDefaults.standard.dictionary(forKey: key) as? [String: UInt32]) ?? [:]
    private static var dirty = false

    /// Bilinen renk (yoksa nil).
    static func color(for path: String?) -> Color? {
        guard let path, let rgb = table[path] else { return nil }
        return Color(rgb: rgb)
    }

    /// Bilinmiyorsa yoldan türetilen sakin bir ton (ilk yükleme; her afiş aynı griye düşmesin).
    static func placeholder(for path: String?) -> Color {
        if let known = color(for: path) { return known.opacity(0.55) }
        guard let path, !path.isEmpty else { return Theme.glass }
        var hash: UInt32 = 2166136261
        for b in path.utf8 { hash = (hash ^ UInt32(b)) &* 16777619 }
        let hue = Double(hash % 360) / 360
        return Color(hue: hue, saturation: 0.28, brightness: 0.22)
    }

    /// Görsel indirildi: rengi hesaplanıp saklanır.
    static func record(_ image: UIImage, path: String) {
        guard table[path] == nil, let rgb = average(image) else { return }
        if table.count > 1500 { table.removeAll(keepingCapacity: true) }
        table[path] = rgb
        dirty = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            flush()
        }
    }

    private static func flush() {
        guard dirty else { return }
        dirty = false
        UserDefaults.standard.set(table, forKey: key)
    }

    /// Ortalama renk, doygunluk en az 0,35, parlaklık 0,35–0,7 arasında (koyu zeminde görünür, bağırmaz).
    nonisolated static func average(_ image: UIImage) -> UInt32? {
        guard let cg = image.cgImage else { return nil }
        var pixel = [UInt8](repeating: 0, count: 4)
        guard let ctx = CGContext(data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.interpolationQuality = .medium
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        let color = UIColor(red: CGFloat(pixel[0]) / 255, green: CGFloat(pixel[1]) / 255, blue: CGFloat(pixel[2]) / 255, alpha: 1)
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        let tuned = UIColor(hue: h, saturation: min(0.85, max(0.35, s * 1.25)), brightness: min(0.7, max(0.35, b)), alpha: 1)
        var r: CGFloat = 0, g: CGFloat = 0, bl: CGFloat = 0
        tuned.getRed(&r, green: &g, blue: &bl, alpha: &a)
        return (UInt32(r * 255) << 16) | (UInt32(g * 255) << 8) | UInt32(bl * 255)
    }
}

extension Color {
    init(rgb: UInt32) {
        self.init(red: Double((rgb >> 16) & 0xFF) / 255, green: Double((rgb >> 8) & 0xFF) / 255, blue: Double(rgb & 0xFF) / 255)
    }
}
