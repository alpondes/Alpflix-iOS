import SwiftUI
import UIKit
import WidgetKit

struct SnapshotEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
    /// Afişler (posterPath → küçük görsel); yoksa afişsiz çizilir.
    let posters: [String: UIImage]
    var isPreview = false

    func poster(_ item: WidgetSnapshot.Item) -> UIImage? { item.posterPath.flatMap { posters[$0] } }

    var hasData: Bool { snapshot.updatedAt > .distantPast || isPreview }
}

/// Özet uygulamanın anahtar zinciri grubundan okunur; afişler TMDB'den alınır. Gece yarısında yeni kayıt
/// (bu akşam ve geri sayım gün değişince yenilenir).
struct SnapshotProvider: TimelineProvider {
    func placeholder(in context: Context) -> SnapshotEntry {
        SnapshotEntry(date: Date(), snapshot: Self.sample, posters: [:], isPreview: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (SnapshotEntry) -> Void) {
        guard let snapshot = WidgetShare.read() else {
            completion(placeholder(in: context))
            return
        }
        Task {
            let posters = await Self.posters(for: snapshot)
            completion(SnapshotEntry(date: Date(), snapshot: snapshot, posters: posters))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SnapshotEntry>) -> Void) {
        let snapshot = WidgetShare.read() ?? .empty
        Task {
            let posters = await Self.posters(for: snapshot)
            let now = Date()
            let calendar = Calendar.current
            let midnight = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now.addingTimeInterval(86_400)
            let entries = [
                SnapshotEntry(date: now, snapshot: snapshot, posters: posters),
                SnapshotEntry(date: midnight, snapshot: snapshot, posters: posters),
            ]
            completion(Timeline(entries: entries, policy: .after(midnight.addingTimeInterval(6 * 3600))))
        }
    }

    /// Widget'ların gösterebileceği ilk afişler (en çok 8), aynı anda.
    static func posters(for snapshot: WidgetSnapshot) async -> [String: UIImage] {
        var paths: [String] = []
        let candidates: [WidgetSnapshot.Item] = Array(snapshot.upNext.prefix(3)) + Array(snapshot.tonight.prefix(3)) + Array(snapshot.upcoming.prefix(3))
        for item in candidates {
            if let path = item.posterPath, !paths.contains(path) { paths.append(path) }
        }
        let items = Array(paths.prefix(8))
        return await withTaskGroup(of: (String, UIImage?).self) { group in
            for path in items {
                group.addTask {
                    guard let url = URL(string: "https://image.tmdb.org/t/p/w185\(path)") else { return (path, nil) }
                    var request = URLRequest(url: url)
                    request.timeoutInterval = 10
                    guard let (data, _) = try? await URLSession.shared.data(for: request),
                          let image = UIImage(data: data) else { return (path, nil) }
                    return (path, image.preparingThumbnail(of: CGSize(width: 120, height: 180)) ?? image)
                }
            }
            var out: [String: UIImage] = [:]
            for await (path, image) in group { if let image { out[path] = image } }
            return out
        }
    }

    /// Galeri önizlemesi (gerçek veri yokken).
    static let sample: WidgetSnapshot = {
        let now = Date()
        func item(_ id: Int, _ title: String, _ s: Int, _ e: Int, _ detail: String?, _ progress: Double?, _ days: Double?) -> WidgetSnapshot.Item {
            WidgetSnapshot.Item(tmdbId: id, type: "tv", title: title, posterPath: nil, season: s, episode: e, detail: detail,
                                progress: progress, date: days.map { now.addingTimeInterval($0 * 86_400) })
        }
        return WidgetSnapshot(
            updatedAt: now,
            tonight: [item(1, "Dizi", 2, 4, nil, nil, 0)],
            upNext: [item(2, "Dizi", 1, 3, nil, 0.4, nil), item(3, "Dizi", 3, 1, nil, nil, nil)],
            upcoming: [item(4, "Dizi", 2, 1, nil, nil, 3)]
        )
    }()
}
