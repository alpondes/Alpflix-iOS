import Foundation
import MobileVLCKit

/// VLC'nin uyarıları içinden yalnız ses eşitleme bildirimlerini alır (3.39). Diğer iletiler okunmadan bırakılır,
/// hiçbiri saklanmaz ve log'a yazılmaz (adres içerebilirler).
final class SyncLogger: NSObject, VLCLogging, @unchecked Sendable {
    private static let shared = SyncLogger()

    var level: VLCLogLevel = .warning
    @MainActor private var handler: ((SyncMessage) -> Void)?
    @MainActor private static var installed = false

    /// Bildirimler son açılan oynatıcıya gider. Günlükçü VLC'ye uygulama boyunca bir kez, ilk oynatmadan önce verilir ve
    /// geri alınmaz: `VLCLibrary.loggers` VLC çalışırken değiştirilirse VLC'nin günlük kilidiyle karşılıklı bekleyip
    /// uygulamayı dondurabilir.
    @MainActor static func listen(_ handler: @escaping (SyncMessage) -> Void) {
        shared.handler = handler
        guard !installed else { return }
        installed = true
        VLCLibrary.shared().loggers = [shared]
    }

    func handleMessage(_ message: String, logLevel level: VLCLogLevel, context: VLCLogContext?) {
        guard let sync = SyncMessage.parse(message) else { return }
        Task { @MainActor in self.handler?(sync) }
    }
}
