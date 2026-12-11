import ActivityKit
import Foundation

/// İndirmeler için Canlı Etkinlik (Aşama 9.1): kilit ekranında ve Dynamic Island'da toplu ilerleme.
/// Uygulamada (`DownloadActivityController`) başlatılır, widget eklentisinde (`DownloadLiveActivity`) çizilir.
struct DownloadActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// Şu an inen: "Dizi · S01B03" ya da film adı.
        var title: String
        /// Bu turdaki indirmelerin ortalama ilerlemesi (0...1).
        var fraction: Double
        var done: Int
        var total: Int
        /// İndirme Wi-Fi bekliyor.
        var waitingWifi: Bool
        /// Hepsi bitti (son durum).
        var finished: Bool
    }

    var startedAt: Date
}
