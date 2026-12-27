import Foundation
import MobileVLCKit

/// VLC'nin uyarıları içinden yalnız ses eşitleme bildirimlerini alır (3.39). Diğer iletiler okunmadan bırakılır,
/// hiçbiri saklanmaz ve log'a yazılmaz (adres içerebilirler).
final class SyncLogger: NSObject, VLCLogging, @unchecked Sendable {
    static let shared = SyncLogger()

    var level: VLCLogLevel = .debug
    @MainActor var handler: ((SyncMessage) -> Void)?

    func handleMessage(_ message: String, logLevel level: VLCLogLevel, context: VLCLogContext?) {
        Self.write(message)
        guard let sync = SyncMessage.parse(message) else { return }
        Task { @MainActor in self.handler?(sync) }
    }

    private static let queue = DispatchQueue(label: "teshis")
    static func write(_ text: String) {
        let line = "\(Date().timeIntervalSince1970) \(text)\n"
        queue.async {
            let url = URL.documentsDirectory.appending(path: "teshis.log")
            if let h = try? FileHandle(forWritingTo: url) { h.seekToEndOfFile(); h.write(Data(line.utf8)); try? h.close() } else { try? Data(line.utf8).write(to: url) }
        }
    }
}
