import CoreGraphics
import Foundation

/// Görüntüye çift dokununca sarma (3.38): solda 10 sn geri, sağda 10 sn ileri. Arka arkaya aynı yana dokunmak her
/// dokunuşta 10 sn daha ekler. Tek dokunuş denetimleri açar/kapatır (`singleTapDelay` kadar beklenir).
struct DoubleTapSeek {
    enum Side { case left, right }

    static let seconds: Int64 = 10
    /// İkinci dokunuş en geç bu kadar sonra gelmeli.
    static let singleTapDelay: TimeInterval = 0.28
    /// Sarma başladıktan sonraki dokunuşlar için daha geniş süre.
    static let chainDelay: TimeInterval = 0.7

    private var last: (side: Side, at: Date)?
    private var chained = false

    static func side(x: CGFloat, width: CGFloat) -> Side { x < width / 2 ? .left : .right }

    /// Sarılacak saniye (geri: eksi); nil: tek dokunuş olabilir, beklenir.
    mutating func tap(_ side: Side, at now: Date = Date()) -> Int64? {
        let limit = chained ? Self.chainDelay : Self.singleTapDelay
        let repeats = last.map { $0.side == side && now.timeIntervalSince($0.at) <= limit } ?? false
        last = (side, now)
        chained = repeats
        guard repeats else { return nil }
        return side == .left ? -Self.seconds : Self.seconds
    }
}
