import Foundation
import MobileVLCKit

/// VLC'nin uyarıları içinden yalnız ses eşitleme bildirimlerini alır (3.39). Diğer iletiler okunmadan bırakılır,
/// hiçbiri saklanmaz ve log'a yazılmaz (adres içerebilirler).
final class SyncLogger: NSObject, VLCLogging, @unchecked Sendable {
    static let shared = SyncLogger()

    var level: VLCLogLevel = .warning
    @MainActor var handler: ((SyncMessage) -> Void)?

    func handleMessage(_ message: String, logLevel level: VLCLogLevel, context: VLCLogContext?) {
        guard let sync = SyncMessage.parse(message) else { return }
        Task { @MainActor in self.handler?(sync) }
    }
}
