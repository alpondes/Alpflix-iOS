import SwiftUI

/// Netflix'te bu haftanın bir numarası; [ref] TMDB eşleşmesi.
struct TopPick: Hashable {
    let title: String
    let ref: MediaRef?
}

/// Ana sayfa panosu (2.0, Android 7.0 ile aynı): bu akşam, bu hafta, dijitale düşenler, bir numara,
/// İzleyeceklerim, bu ay.
@MainActor
@Observable
final class DashboardModel {
    var week: [CalendarEntry]?
    var drops: [DigitalDrop]?
    var top: TopPick?

    func loadCalendar(_ store: LibraryStore) async {
        week = await EpisodeCalendar.load(store)
        WidgetFeed.update(calendar: week ?? [])
    }

    func loadNetwork() async {
        async let d = TMDBClient.shared.digitalDrops()
        async let t = try? NetflixTop10Store.shared.load()
        drops = await d.recent
        if let result = await t, let first = result.tv?.entries.first {
            top = TopPick(title: first.row.label, ref: result.matches["\(Top10Category.tv.rawValue)|\(first.row.title)"])
        }
    }

    /// Pazartesiden başlayan bu hafta.
    static func weekDays(_ now: Date = Date()) -> [Date] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        calendar.timeZone = .current
        let start = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? calendar.startOfDay(for: now)
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }
}

/// Ana sayfa panosu (4.0, Alptrack'in istatistik kartları gibi): sade kartlar — küçük turuncu simge, büyük sayı,
/// altında etiket. Düz yüzey, ince kenar; dolu renkli kutu yok.
struct HomeDashboard: View {
    @Environment(LibraryStore.self) private var store
    @State private var model = DashboardModel()

    private var columns: [GridItem] {
        [GridItem(.adaptive(minimum: Theme.s(150)), spacing: Theme.tileGap, alignment: .top)]
    }

    var body: some View {
        let calendar = Calendar.current
        let days = DashboardModel.weekDays()
        let entries = model.week ?? []
        let tonight = entries.filter { calendar.isDateInToday($0.date) }
        let thisWeek = entries.filter { e in days.contains { calendar.isDate(e.date, inSameDayAs: $0) } }.count
        let planned = store.titles(with: .PLAN_TO_WATCH).count
        let minutes = StatsSummary.make(store, period: .month).minutes
        let loading = model.week == nil

        LazyVGrid(columns: columns, spacing: Theme.tileGap) {
            NavigationLink(value: LibraryRoute.calendar) {
                StatCard(icon: "moon.stars", value: loading ? "—" : "\(tonight.count)", label: L.dashTonight,
                         detail: tonight.isEmpty ? L.dashTonightNone : Array(Set(tonight.map(\.ref.title))).sorted().joined(separator: ", "))
            }
            .buttonStyle(.plain)
            NavigationLink(value: LibraryRoute.calendar) {
                StatCard(icon: "calendar", value: loading ? "—" : "\(thisWeek)", label: L.dashWeek, detail: L.calendar)
            }
            .buttonStyle(.plain)
            NavigationLink(value: PlatformsRoute(tab: .drops)) {
                StatCard(icon: "play.tv", value: model.drops.map { "\($0.count)" } ?? "—", label: L.dashDrops, detail: L.dashDropsDetail)
            }
            .buttonStyle(.plain)
            topCard
            NavigationLink { LibraryView() } label: {
                StatCard(icon: "bookmark", value: "\(planned)", label: L.watchlist)
            }
            .buttonStyle(.plain)
            NavigationLink(value: LibraryRoute.stats) {
                StatCard(icon: "clock", value: L.dashHours(minutes / 60), label: L.dashMonth)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, Theme.gutter)
        .task(id: store.titles.count) { await model.loadCalendar(store) }
        .task {
            // Ağ istekleri ana sayfanın kendi satırlarından sonra.
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            await model.loadNetwork()
        }
    }

    /// Netflix'te bu haftanın bir numarası: sayı yerine ad.
    @ViewBuilder
    private var topCard: some View {
        let card = StatCard(icon: "flame", value: model.top.map { $0.ref?.title ?? $0.title } ?? "—", label: L.dashTop, textValue: true)
        if let ref = model.top?.ref {
            NavigationLink(value: ref) { card }.buttonStyle(.plain)
        } else {
            NavigationLink(value: PlatformsRoute(tab: .top10)) { card }.buttonStyle(.plain)
        }
    }
}

/// Sade istatistik kartı (Alptrack'in `SCard`'ı gibi): turuncu simge, büyük değer, etiket ve isteğe bağlı kısa not.
struct StatCard: View {
    let icon: String
    let value: String
    let label: String
    var detail: String? = nil
    /// Değer sayı değil ad ise (Netflix 1 numara) gövde yazısıyla.
    var textValue = false

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.s(6)) {
            Image(systemName: icon)
                .font(.system(size: Theme.s(15), weight: .semibold))
                .foregroundStyle(Theme.accent)
                .padding(.bottom, Theme.s(4))
            Text(value)
                .font(textValue ? Theme.title(18) : Theme.mono(26).weight(.bold))
                .tracking(textValue ? -0.3 : 0)
                .foregroundStyle(Theme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label)
                .font(Theme.body(12))
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(1)
            if let detail {
                Text(detail)
                    .font(Theme.body(11))
                    .foregroundStyle(Theme.textSecondary.opacity(0.75))
                    .lineLimit(1)
            }
        }
        .padding(Theme.s(16))
        .frame(maxWidth: .infinity, minHeight: Theme.s(128), alignment: .topLeading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous).strokeBorder(Theme.border, lineWidth: 1))
        .contentShape(RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous))
        .contentShape(.hoverEffect, RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous))
        .hoverEffect(.lift)
    }
}
