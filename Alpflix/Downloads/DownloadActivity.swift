import ActivityKit
import Foundation

/// Canlı Etkinlik durumu: bu turda (etkinlik açıkken) başlayan indirmelerden (Aşama 9.1). Saf hesap, testli.
enum DownloadSummary {
    static func state(_ batch: [DownloadItem], wifi: Bool) -> DownloadActivityAttributes.ContentState? {
        guard !batch.isEmpty else { return nil }
        let running = batch.filter { $0.state == .running }
        let done = batch.filter { $0.state == .done }.count
        let fraction = batch.map { $0.state == .done ? 1 : $0.fraction }.reduce(0, +) / Double(batch.count)
        let current = running.sorted { $0.createdAt < $1.createdAt }.first
        return DownloadActivityAttributes.ContentState(
            title: current.map(label) ?? "",
            fraction: min(1, max(0, fraction)),
            done: done,
            total: batch.count,
            waitingWifi: !wifi && !running.isEmpty,
            finished: running.isEmpty
        )
    }

    static func label(_ item: DownloadItem) -> String {
        guard let season = item.season, let episode = item.episode else { return item.ref.title }
        return "\(item.ref.title) · \(episodeCode(season, episode))"
    }
}

/// Etkinliği başlatır, günceller (en sık 5 sn'de bir; durum değişince hemen) ve bitince kapatır. Mac'te ya da
/// kullanıcı Canlı Etkinlikleri kapattıysa hiçbir şey yapmaz.
@MainActor
final class DownloadActivityController {
    static let shared = DownloadActivityController()

    private var activity: Activity<DownloadActivityAttributes>?
    private var batch: Set<String> = []
    private var lastUpdate = Date.distantPast
    private var lastState: DownloadActivityAttributes.ContentState?

    private var available: Bool {
        !Platform.isMac && ActivityAuthorizationInfo().areActivitiesEnabled
    }

    func refresh(_ items: [DownloadItem], wifi: Bool, force: Bool = false) {
        guard available else { return }
        let running = items.filter { $0.state == .running }
        if activity == nil {
            guard !running.isEmpty else { return }
            batch = Set(running.map(\.id))
        } else {
            batch.formUnion(running.map(\.id))
        }
        let members = items.filter { batch.contains($0.id) }
        guard let state = DownloadSummary.state(members, wifi: wifi) else { return end(nil) }
        let changed = lastState.map { $0.done != state.done || $0.total != state.total || $0.waitingWifi != state.waitingWifi || $0.title != state.title } ?? true
        guard force || changed || state.finished || Date().timeIntervalSince(lastUpdate) >= 5 else { return }
        lastUpdate = Date()
        lastState = state
        let content = ActivityContent(state: state, staleDate: nil)
        if state.finished { return end(content) }
        if let activity {
            Task { await activity.update(content) }
        } else {
            activity = try? Activity.request(attributes: DownloadActivityAttributes(startedAt: Date()), content: content, pushType: nil)
        }
    }

    private func end(_ content: ActivityContent<DownloadActivityAttributes.ContentState>?) {
        let current = activity
        activity = nil
        batch = []
        lastState = nil
        guard let current else { return }
        Task { await current.end(content, dismissalPolicy: .default) }
    }
}
