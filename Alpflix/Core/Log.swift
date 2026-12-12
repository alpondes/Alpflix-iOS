import Foundation
import Observation
import os

/// Kayıt (Aşama 4): sessizce yutulan hatalar yerine kategoriye göre `os.Logger`. Adresler ve kişisel veri
/// `privacy: .private` ile yazılır; eklenti adresleri hiç yazılmaz (yalnız `maskedUrl`).
enum Log {
    static let store = Logger(subsystem: "com.alpflix.ios", category: "store")
    static let sync = Logger(subsystem: "com.alpflix.ios", category: "sync")
    static let backup = Logger(subsystem: "com.alpflix.ios", category: "backup")
    static let network = Logger(subsystem: "com.alpflix.ios", category: "network")
}

/// Kullanıcıya gösterilecek kısa uyarı (veri kaybına yol açabilecek hatalar). `RootView` gösterir.
@MainActor
@Observable
final class AppAlert {
    static let shared = AppAlert()
    var message: String?

    func show(_ text: String) {
        message = text
    }
}
