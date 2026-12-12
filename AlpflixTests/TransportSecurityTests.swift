import Foundation
import Testing
@testable import Alpflix

/// ATS ayarları (Aşama 9.4): HTTP eklentiler için genel izin açık kalır, bilinen alanlarda HTTPS zorunlu.
/// `NSAllowsArbitraryLoadsForMedia` / `NSAllowsLocalNetworking` / `...InWebContent` eklenirse iOS genel izni yok sayar
/// ve HTTP eklentiler bozulur; bu test onu da yakalar.
struct TransportSecurityTests {
    private var ats: [String: Any] {
        (Bundle.main.object(forInfoDictionaryKey: "NSAppTransportSecurity") as? [String: Any]) ?? [:]
    }

    @Test func httpAddonsKeepWorking() {
        #expect(ats["NSAllowsArbitraryLoads"] as? Bool == true)
        for key in ["NSAllowsArbitraryLoadsForMedia", "NSAllowsArbitraryLoadsInWebContent", "NSAllowsLocalNetworking"] {
            #expect(ats[key] == nil, "\(key) genel izni kapatır")
        }
    }

    @Test func knownHostsRequireHTTPS() throws {
        let domains = try #require(ats["NSExceptionDomains"] as? [String: [String: Any]])
        for host in ["api.themoviedb.org", "image.tmdb.org", "query.wikidata.org", "tr.wikipedia.org", "itunes.apple.com",
                     "www.youtube-nocookie.com", "i.ytimg.com", "api.theintrodb.org", "api.introdb.app", "sub.wyzie.io", "api.trakt.tv"] {
            let rule = domains.first { key, value in
                host == key || (host.hasSuffix("." + key) && value["NSIncludesSubdomains"] as? Bool == true)
            }?.value
            #expect(rule != nil, "\(host) için kural yok")
            #expect(rule?["NSExceptionAllowsInsecureHTTPLoads"] as? Bool == false)
        }
    }
}
