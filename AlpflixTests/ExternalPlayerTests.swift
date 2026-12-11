import Foundation
import Testing
@testable import Alpflix

/// Harici oynatıcı bağlantıları (Aşama 7.2).
struct ExternalPlayerTests {
    private let stream = URL(string: "https://debrid.example/d/AB12/Dizi.S01E02.mkv?token=x&y=1")!

    @Test func infuseVeVLC() throws {
        let infuse = try #require(ExternalPlayerApp.infuse.link(for: stream))
        #expect(infuse.scheme == "infuse")
        let value = try #require(URLComponents(url: infuse, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "url" }?.value)
        #expect(value == stream.absoluteString)
        #expect(infuse.absoluteString.hasPrefix("infuse://x-callback-url/play?url=https%3A%2F%2F"))
        // & ve = adresin içinde kalır, bağlantının sorgusunu bölmez.
        #expect(URLComponents(url: infuse, resolvingAgainstBaseURL: false)?.queryItems?.count == 1)

        let vlc = try #require(ExternalPlayerApp.vlc.link(for: stream))
        #expect(vlc.absoluteString.hasPrefix("vlc-x-callback://x-callback-url/stream?url="))
        #expect(URLComponents(url: vlc, resolvingAgainstBaseURL: false)?.queryItems?.first?.value == stream.absoluteString)
    }

    @Test func outplayer() throws {
        let link = try #require(ExternalPlayerApp.outplayer.link(for: URL(string: "https://debrid.example/f.mkv")!))
        #expect(link.absoluteString == "outplayer://https://debrid.example/f.mkv")
    }

    @Test func yalnizHttp() {
        #expect(ExternalPlayerApp.infuse.link(for: URL(string: "magnet:?xt=urn:btih:abc")!) == nil)
        #expect(ExternalPlayerApp.vlc.link(for: URL(fileURLWithPath: "/tmp/a.mkv")) == nil)
    }
}
