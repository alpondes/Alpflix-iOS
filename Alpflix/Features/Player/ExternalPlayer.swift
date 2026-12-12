import SwiftUI
import UIKit

/// Harici oynatıcı (Android `ExternalPlayer`, Aşama 7.2): akış adresi uygulamanın URL şemasıyla verilir.
/// Adres (debrid anahtarı içerebilir) yalnız açılan uygulamaya gider; log'a ve hata metnine yazılmaz.
enum ExternalPlayerApp: String, CaseIterable, Identifiable {
    case infuse, vlc, outplayer

    var id: String { rawValue }

    var name: String {
        switch self {
        case .infuse: return L.externalInfuse
        case .vlc: return L.externalVLC
        case .outplayer: return L.externalOutplayer
        }
    }

    /// Uygulamanın akış bağlantısı; yalnız http(s) adresler.
    /// Infuse: `infuse://x-callback-url/play?url=…`, VLC: `vlc-x-callback://x-callback-url/stream?url=…`,
    /// Outplayer: `outplayer://` + adres.
    func link(for stream: URL) -> URL? {
        guard let scheme = stream.scheme?.lowercased(), scheme == "http" || scheme == "https" else { return nil }
        let encoded = ExternalPlayer.encode(stream.absoluteString)
        switch self {
        case .infuse: return URL(string: "infuse://x-callback-url/play?url=\(encoded)")
        case .vlc: return URL(string: "vlc-x-callback://x-callback-url/stream?url=\(encoded)")
        case .outplayer: return URL(string: "outplayer://\(stream.absoluteString)")
        }
    }
}

enum ExternalPlayer {
    /// Sorgu değeri için sıkı kodlama: adresin `&`, `?`, `=` ve `/` karakterleri de kodlanır.
    static func encode(_ value: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }

    /// Ayarlarda seçilen uygulama; nil: Alpflix'in kendi oynatıcısı.
    static var preferred: ExternalPlayerApp? {
        UserDefaults.standard.string(forKey: SettingsKeys.externalPlayer).flatMap(ExternalPlayerApp.init(rawValue:))
    }

    /// Uygulama yüklü değilse ya da açılamazsa `false`.
    @MainActor
    static func open(_ app: ExternalPlayerApp, stream: URL, completion: @escaping @MainActor (Bool) -> Void) {
        guard let link = app.link(for: stream) else { return completion(false) }
        Task { @MainActor in
            completion(await UIApplication.shared.open(link))
        }
    }
}

/// "Harici oynatıcıda aç" alt menüsü: kaynak satırında ve oynatıcıda.
struct ExternalPlayerMenu<Label: View>: View {
    let stream: URL
    let opened: () -> Void
    let failed: (String) -> Void
    @ViewBuilder let label: () -> Label

    var body: some View {
        Menu {
            ForEach(ExternalPlayerApp.allCases) { app in
                Button(app.name) {
                    ExternalPlayer.open(app, stream: stream) { ok in
                        if ok { opened() } else { failed(L.externalPlayerMissing(app.name)) }
                    }
                }
            }
        } label: {
            label()
        }
    }
}
