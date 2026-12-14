import SwiftUI
import UIKit

/// Dizi bitiş kartının verisi (Aşama 7.7; Android `SeriesFinish` ile aynı): bölüm, süre, ilk ve son izleme, gün sayısı,
/// bir günde en çok bölüm.
struct SeriesFinish: Equatable {
    let episodes: Int
    let minutes: Int
    let firstAt: Date
    let lastAt: Date
    /// İlk ve son bölüm arasındaki gün (aynı gün = 1).
    let days: Int
    let bestDay: Int
    let seasons: Int

    /// `events`: dizinin izleme kayıtları (tekrarlar dahil); `episodeMinutes`: bölüm süresi.
    static func of(_ events: [WatchEvent], episodeMinutes: Int, calendar: Calendar) -> SeriesFinish? {
        let tv = events.filter { $0.type == .tv && $0.season != nil && $0.episode != nil }
        let episodes = Set(tv.map { EpisodeRef(season: $0.season!, episode: $0.episode!) })
        guard !episodes.isEmpty, let first = tv.map(\.watchedAt).min(), let last = tv.map(\.watchedAt).max() else { return nil }
        let firstDay = calendar.startOfDay(for: first)
        let lastDay = calendar.startOfDay(for: last)
        let perDay = Dictionary(grouping: tv) { calendar.startOfDay(for: $0.watchedAt) }.mapValues(\.count)
        return SeriesFinish(
            episodes: episodes.count,
            minutes: tv.count * episodeMinutes,
            firstAt: first,
            lastAt: last,
            days: (calendar.dateComponents([.day], from: firstDay, to: lastDay).day ?? 0) + 1,
            bestDay: perDay.values.max() ?? 0,
            seasons: Set(episodes.map(\.season).filter { $0 > 0 }).count
        )
    }

    /// Bütün normal bölümler (özel sezon hariç) izlendi mi.
    static func isComplete(watched: Set<EpisodeRef>, episodeCounts: [Int: Int]) -> Bool {
        let regular = episodeCounts.filter { $0.key > 0 }
        guard !regular.isEmpty, regular.values.reduce(0, +) > 0 else { return false }
        return regular.allSatisfy { season, count in count == 0 || (1...count).allSatisfy { watched.contains(EpisodeRef(season: season, episode: $0)) } }
    }

    static let endedStatuses: Set<String> = ["Ended", "Canceled"]
}

/// Son izlenen dizi bitmiş (sona ermiş ya da iptal) ve bütün bölümleri izlendiyse kart bir kez açılır.
/// Oynatıcı açıkken beklenir; gösterilenler cihazda tutulur.
@MainActor
@Observable
final class SeriesFinishWatcher {
    static let shared = SeriesFinishWatcher()

    /// Oynatıcı açık mı (kart oynatıcının üstüne açılmaz).
    var playbackActive = false
    var pending: Int?

    @ObservationIgnored private var checking = Set<Int>()

    var presented: Int? { playbackActive ? nil : pending }

    private var shown: Set<String> {
        get { Set(UserDefaults.standard.stringArray(forKey: SettingsKeys.finishedSeriesShown) ?? []) }
        set { UserDefaults.standard.set(Array(newValue), forKey: SettingsKeys.finishedSeriesShown) }
    }

    func check(_ store: LibraryStore) {
        guard let last = store.events.last(where: { $0.type == .tv }), Date().timeIntervalSince(last.watchedAt) < 3600 else { return }
        let id = last.tmdbId
        guard !shown.contains("\(id)"), checking.insert(id).inserted else { return }
        Task {
            defer { checking.remove(id) }
            guard let d = try? await TMDBClient.shared.detail(.tv, id, fresh: false),
                  SeriesFinish.endedStatuses.contains(d.status ?? "") else { return }
            let counts = Dictionary(d.regularSeasons.map { ($0.seasonNumber, $0.episodeCount ?? 0) }, uniquingKeysWith: { a, _ in a })
            if SeriesFinish.isComplete(watched: store.watchedEpisodes(id), episodeCounts: counts) {
                pending = id
            }
        }
    }

    func dismiss() {
        if let id = pending { shown.insert("\(id)") }
        pending = nil
    }
}

/// Dizi bitiş kartı (yeni tasarımla): afiş, sayılar, tarih aralığı, paylaş.
struct SeriesFinishView: View {
    let tmdbId: Int
    @Environment(LibraryStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var detail: TMDBDetail?
    @State private var poster: UIImage?
    @State private var shareImage: UIImage?

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 18) {
                    if let finish {
                        card(finish, poster: poster)
                            .frame(maxWidth: 420)
                        HStack(spacing: 10) {
                            if let shareImage {
                                ShareLink(item: Image(uiImage: shareImage), message: Text(shareText(finish)),
                                          preview: SharePreview(title, image: Image(uiImage: shareImage))) {
                                    Label(L.finishShare, systemImage: "square.and.arrow.up")
                                        .font(Theme.body(15).weight(.semibold))
                                        .padding(.horizontal, 18).padding(.vertical, 11)
                                        .background(Theme.accent, in: Capsule())
                                        .foregroundStyle(Theme.onAccent)
                                }
                            }
                            Button(L.playerClose) { dismiss() }
                                .font(Theme.body(15))
                                .padding(.horizontal, 18).padding(.vertical, 11)
                                .background(Theme.surfaceHigh, in: Capsule())
                                .foregroundStyle(Theme.text)
                        }
                    } else {
                        ProgressView().tint(Theme.accent).padding(.top, 80)
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity)
            }
        }
        .task {
            detail = try? await TMDBClient.shared.detail(.tv, tmdbId)
            if let url = TMDBImage.poster(detail?.posterPath ?? store.titles["tv:\(tmdbId)"]?.ref.posterPath, size: "w500"),
               let data = try? await HTTP.data(url, timeout: 20) {
                poster = UIImage(data: data)
            }
            if let finish {
                let renderer = ImageRenderer(content: card(finish, poster: poster).frame(width: 360))
                renderer.scale = 3
                shareImage = renderer.uiImage
            }
        }
    }

    private var title: String { detail?.displayTitle ?? store.titles["tv:\(tmdbId)"]?.ref.title ?? "" }

    private var finish: SeriesFinish? {
        let minutes = store.facts("tv:\(tmdbId)")?.minutes ?? detail?.episodeRunTime?.first ?? 42
        return SeriesFinish.of(store.events.filter { $0.type == .tv && $0.tmdbId == tmdbId }, episodeMinutes: minutes, calendar: .current)
    }

    private func shareText(_ f: SeriesFinish) -> String { L.finishShareText(title, f.episodes, f.minutes / 60) }

    private func card(_ f: SeriesFinish, poster: UIImage?) -> some View {
        let dates = DateFormatter()
        dates.locale = Locale(identifier: "tr_TR")
        dates.setLocalizedDateFormatFromTemplate("d MMMM yyyy")
        return VStack(spacing: 14) {
            Image(systemName: "party.popper.fill").font(.system(size: Theme.s(28))).foregroundStyle(Theme.accent)
            Text(L.finishTitle).font(Theme.title(28)).tracking(-0.6).foregroundStyle(Theme.text)
            RoundedRectangle(cornerRadius: Theme.posterRadius)
                .fill(Theme.surfaceHigh)
                .aspectRatio(2 / 3, contentMode: .fit)
                .overlay {
                    if let poster { Image(uiImage: poster).resizable().aspectRatio(contentMode: .fill) }
                }
                .clipShape(RoundedRectangle(cornerRadius: Theme.posterRadius))
                .overlay(RoundedRectangle(cornerRadius: Theme.posterRadius).strokeBorder(Theme.hairline, lineWidth: 1))
                .frame(width: 160)
            Text(title).font(Theme.title(22)).foregroundStyle(Theme.text).multilineTextAlignment(.center)
            HStack(spacing: 10) {
                stat("\(f.episodes)", L.finishEpisodes)
                stat("\(f.minutes / 60)", L.finishHours)
                stat("\(f.days)", L.finishDays)
            }
            Text(L.finishDates(dates.string(from: f.firstAt), dates.string(from: f.lastAt)))
                .font(Theme.body(13)).foregroundStyle(Theme.textSecondary).multilineTextAlignment(.center)
            Text(L.finishBestDay(f.bestDay)).font(Theme.body(13)).foregroundStyle(Theme.textSecondary)
            Text("ALPFLIX").font(Theme.body(10).weight(.semibold)).tracking(2).foregroundStyle(Theme.textSecondary.opacity(0.7)).padding(.top, 4)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 24))
        .overlay(GlassBorder(radius: 24))
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(Theme.mono(26).weight(.semibold)).foregroundStyle(Theme.text)
            Text(label).font(Theme.body(12)).foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Theme.surfaceHigh, in: RoundedRectangle(cornerRadius: 14))
    }
}
