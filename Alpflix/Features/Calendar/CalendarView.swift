import SwiftUI
import UserNotifications

/// Takvimdeki tek bölüm.
struct CalendarEntry: Identifiable, Hashable {
    let ref: MediaRef
    let imdbId: String?
    let season: Int
    let episode: Int
    let name: String?
    let date: Date

    var id: String { "\(ref.id):\(season):\(episode)" }
}

/// Takvim (Android ile aynı, kullanıcı kararı): en az bir bölümü izlenmiş ve bırakılmamış dizilerin bölümleri.
/// İzleyeceklerim'deki henüz izlenmemiş yapımlar takvime girmez.
enum EpisodeCalendar {
    /// Takvimdeki diziler: izleme kaydı olan, "Bıraktım" olmayan.
    @MainActor
    static func series(_ store: LibraryStore) -> [Int] {
        let watched = Set(store.events.filter { $0.type == .tv }.map(\.tmdbId))
        return watched.filter { store.titles["tv:\($0)"]?.status != .DROPPED }.sorted()
    }

    /// Varsayılan aralık: son 7 gün ve önümüzdeki 60 gün (bildirimler için).
    @MainActor
    static func load(_ store: LibraryStore) async -> [CalendarEntry] {
        let today = Calendar.current.startOfDay(for: Date())
        return await load(store, from: today.addingTimeInterval(-7 * 86400), until: today.addingTimeInterval(60 * 86400))
    }

    @MainActor
    static func load(_ store: LibraryStore, from: Date, until: Date) async -> [CalendarEntry] {
        let ids = series(store)
        let imdb = Dictionary(ids.map { ($0, store.titles["tv:\($0)"]?.imdbId) }, uniquingKeysWith: { a, _ in a })
        // Diziler aynı anda (en çok 4, Android ile aynı), sonuçlar birleştirilir.
        let perSeries: [[CalendarEntry]] = await ids.concurrentMap(limit: 4) { id in
            await entriesFor(id, imdbId: imdb[id] ?? nil, from: from, until: until)
        }
        var seen = Set<String>()
        return perSeries.flatMap { $0 }
            .filter { seen.insert($0.id).inserted }
            .sorted {
                if $0.date != $1.date { return $0.date < $1.date }
                if $0.ref.title.lowercased() != $1.ref.title.lowercased() { return $0.ref.title.lowercased() < $1.ref.title.lowercased() }
                return ($0.season, $0.episode) < ($1.season, $1.episode)
            }
    }

    private static func entriesFor(_ id: Int, imdbId: String?, from: Date, until: Date) async -> [CalendarEntry] {
        var entries: [CalendarEntry] = []
        guard let d = try? await TMDBClient.shared.detail(.tv, id) else { return [] }
        let ref = d.ref(.tv)
        let seasons = Set([d.lastEpisodeToAir?.seasonNumber, d.nextEpisodeToAir?.seasonNumber].compactMap { $0 })
        for number in seasons {
            guard let season = try? await TMDBClient.shared.season(ref.tmdbId, number) else { continue }
            for e in season.episodes {
                guard let date = dateOf(e.airDate), date >= from, date <= until else { continue }
                entries.append(CalendarEntry(ref: ref, imdbId: d.imdb ?? imdbId, season: e.seasonNumber,
                                             episode: e.episodeNumber, name: e.name, date: date))
            }
        }
        return entries
    }
}

/// Takvim tarih hesapları (Android `CalendarMath`): hafta pazartesi başlar.
enum CalendarMath {
    static func weekStart(_ date: Date, calendar: Calendar) -> Date {
        let day = calendar.startOfDay(for: date)
        let offset = (calendar.component(.weekday, from: day) + 5) % 7
        return calendar.date(byAdding: .day, value: -offset, to: day) ?? day
    }

    /// Haftanın 7 günü (pazartesi–pazar).
    static func week(_ date: Date, calendar: Calendar) -> [Date] {
        let start = weekStart(date, calendar: calendar)
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    /// Ay ızgarası: pazartesiyle başlayan tam haftalar; ayın dışındaki hücreler nil.
    static func monthGrid(_ date: Date, calendar: Calendar) -> [Date?] {
        guard let interval = calendar.dateInterval(of: .month, for: date),
              let count = calendar.range(of: .day, in: .month, for: date)?.count else { return [] }
        let first = calendar.startOfDay(for: interval.start)
        let leading = (calendar.component(.weekday, from: first) + 5) % 7
        var cells: [Date?] = Array(repeating: nil, count: leading)
        cells += (0..<count).compactMap { calendar.date(byAdding: .day, value: $0, to: first) }
        cells += Array(repeating: nil, count: (7 - cells.count % 7) % 7)
        return cells
    }

    /// Ajanda penceresi (8.5): başlangıç gününden itibaren gün sayısı.
    static let agendaDays = 14

    /// Ajanda: penceredeki bölümler, yalnız bölümü olan günler, güne göre sıralı.
    static func agenda<T>(_ items: [T], date: (T) -> Date, from: Date, days: Int = agendaDays, calendar: Calendar) -> [AgendaDay<T>] {
        let start = calendar.startOfDay(for: from)
        guard let end = calendar.date(byAdding: .day, value: days, to: start) else { return [] }
        let inRange = items.filter { date($0) >= start && date($0) < end }
        let grouped = Dictionary(grouping: inRange) { calendar.startOfDay(for: date($0)) }
        return grouped.keys.sorted().map { AgendaDay(day: $0, items: grouped[$0] ?? []) }
    }
}

/// Ajandada bir gün ve bölümleri.
struct AgendaDay<T>: Identifiable {
    let day: Date
    let items: [T]
    var id: Date { day }
}

/// Yeni bölüm bildirimleri: çıkış günü seçilen saatte (varsayılan 10.00; 8.11), en çok 40 bildirim (iOS sınırı 64).
enum EpisodeAlerts {
    private static let prefix = "ep:"
    private static let lastRefreshKey = SettingsKeys.episodeAlertsRefreshed
    /// Varsayılan bildirim saati: gece yarısından dakika.
    static let defaultMinutes = 10 * 60

    static var enabled: Bool { UserDefaults.standard.bool(forKey: SettingsKeys.episodeAlerts) }

    /// Seçilen saat (gece yarısından dakika, 0...1439).
    static var minutes: Int {
        guard UserDefaults.standard.object(forKey: SettingsKeys.episodeAlertMinutes) != nil else { return defaultMinutes }
        return clamp(UserDefaults.standard.integer(forKey: SettingsKeys.episodeAlertMinutes))
    }

    static func clamp(_ minutes: Int) -> Int { min(23 * 60 + 59, max(0, minutes)) }

    /// Çıkış gününün seçilen saati (takvim tetikleyicisi için).
    static func components(for date: Date, minutes: Int, calendar: Calendar) -> DateComponents {
        var components = calendar.dateComponents([.year, .month, .day], from: date)
        let m = clamp(minutes)
        components.hour = m / 60
        components.minute = m % 60
        return components
    }

    /// Saat seçicisi için bugünün o saati; seçilen tarihten dakika.
    static func date(minutes: Int, calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .minute, value: clamp(minutes), to: calendar.startOfDay(for: Date())) ?? Date()
    }

    static func minuteOfDay(_ date: Date, calendar: Calendar = .current) -> Int {
        let c = calendar.dateComponents([.hour, .minute], from: date)
        return clamp((c.hour ?? 10) * 60 + (c.minute ?? 0))
    }

    static func schedule(_ entries: [CalendarEntry]) async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(prefix) }
        center.removePendingNotificationRequests(withIdentifiers: pending)
        guard enabled else { return }
        let today = Calendar.current.startOfDay(for: Date())
        for entry in entries.filter({ $0.date >= today }).prefix(40) {
            let components = Self.components(for: entry.date, minutes: Self.minutes, calendar: .current)
            let content = UNMutableNotificationContent()
            content.title = entry.ref.title
            content.body = L.episodeAlert(episodeCode(entry.season, entry.episode), entry.name)
            content.sound = .default
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: prefix + entry.id, content: content, trigger: trigger))
        }
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: lastRefreshKey)
    }

    /// Ana sayfadan günde bir: açıksa bildirimler yenilenir.
    @MainActor
    static func refreshIfNeeded(_ store: LibraryStore) async {
        guard enabled else { return }
        let last = UserDefaults.standard.double(forKey: lastRefreshKey)
        guard Date().timeIntervalSince1970 - last > 12 * 3600 else { return }
        await schedule(await EpisodeCalendar.load(store))
    }
}

enum CalendarMode: String, CaseIterable, Identifiable {
    case agenda, week, month
    var id: String { rawValue }
    var label: String {
        switch self {
        case .agenda: return L.calendarAgenda
        case .week: return L.calendarWeek
        case .month: return L.calendarMonth
        }
    }
}

/// Takvim (Android ile aynı): hafta ve ay görünümü, önceki/sonraki, Bugün; ayda bir güne dokununca o günün bölümleri.
struct CalendarView: View {
    @Environment(LibraryStore.self) private var store
    @State private var entries: [CalendarEntry]?
    /// Son seçilen görünüm kalıcı (8.5).
    @AppStorage(SettingsKeys.calendarMode) private var mode: CalendarMode = .week
    @State private var anchor = Calendar.current.startOfDay(for: Date())
    @AppStorage(SettingsKeys.episodeAlerts) private var alerts = false
    @AppStorage(SettingsKeys.episodeAlertMinutes) private var alertMinutes = EpisodeAlerts.defaultMinutes

    private var calendar: Calendar { Calendar.current }

    private var range: (from: Date, until: Date) {
        switch mode {
        case .agenda:
            return (anchor, calendar.date(byAdding: .day, value: CalendarMath.agendaDays, to: anchor) ?? anchor)
        case .week:
            let days = CalendarMath.week(anchor, calendar: calendar)
            return (days.first ?? anchor, calendar.date(byAdding: .day, value: 1, to: days.last ?? anchor) ?? anchor)
        case .month:
            let interval = calendar.dateInterval(of: .month, for: anchor)
            return (interval?.start ?? anchor, interval?.end ?? anchor)
        }
    }

    var body: some View {
        // Yeni tarz (3.36): büyük başlık, cam görünüm seçici, cam tarih gezgini; günler cam kartlarda.
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.s(18)) {
                PageHeader(title: L.calendar, subtitle: rangeTitle) {
                    Button { anchor = calendar.startOfDay(for: Date()) } label: { GlassPillLabel(title: L.calendarToday) }
                        .buttonStyle(.plain)
                }
                .padding(.top, 4)
                HStack(spacing: 10) {
                    GlassSegmented(options: CalendarMode.allCases.map { ($0.label, $0) }, selection: $mode)
                        .frame(maxWidth: 420)
                    Spacer(minLength: 0)
                    Button { move(-1) } label: { GlassCircleIcon(icon: "chevron.left") }
                        .buttonStyle(.plain).accessibilityLabel(L.calendarPrevious)
                    Button { move(1) } label: { GlassCircleIcon(icon: "chevron.right") }
                        .buttonStyle(.plain).accessibilityLabel(L.calendarNext)
                }
                .padding(.horizontal, Theme.gutter)
                Group {
                    if let entries {
                        days(entries)
                    } else {
                        HStack(spacing: 10) {
                            ProgressView().tint(Theme.accent)
                            Text(L.calendarLoading).font(Theme.body(14)).foregroundStyle(Theme.textSecondary)
                        }
                        .padding(.vertical, 20)
                    }
                }
                .padding(.horizontal, Theme.gutter)
                alertsCard.padding(.horizontal, Theme.gutter)
            }
            .frame(maxWidth: 900, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, 24)
        }
        .glassPage(L.calendar)
        .task(id: "\(mode.rawValue)-\(range.from.timeIntervalSince1970)") { await reload() }
        .refreshable { await reload() }
        .onChange(of: alerts) { _, on in
            Task {
                if on { _ = await ReminderScheduler.requestPermission() }
                await EpisodeAlerts.schedule(await EpisodeCalendar.load(store))
            }
        }
        // Saat değişince bildirimler yeniden kurulur (8.11).
        .onChange(of: alertMinutes) { _, _ in
            Task { await EpisodeAlerts.schedule(await EpisodeCalendar.load(store)) }
        }
    }

    @ViewBuilder
    private func days(_ entries: [CalendarEntry]) -> some View {
        let byDay = Dictionary(grouping: entries) { calendar.startOfDay(for: $0.date) }
        VStack(alignment: .leading, spacing: Theme.s(18)) {
            switch mode {
            case .agenda:
                let days = CalendarMath.agenda(entries, date: \.date, from: anchor, calendar: calendar)
                if days.isEmpty { emptyCard(L.calendarEmptyAgenda) }
                ForEach(days) { group in daySection(group.day, group.items) }
            case .week:
                if entries.isEmpty { emptyCard(L.calendarEmptyWeek) }
                ForEach(CalendarMath.week(anchor, calendar: calendar), id: \.self) { day in
                    let items = byDay[day] ?? []
                    if items.isEmpty {
                        // Boş gün: tek satırda soluk başlık (sayfa kısalır).
                        dayHeader(day).opacity(0.55)
                    } else {
                        daySection(day, items)
                    }
                }
            case .month:
                monthGrid(byDay).padding(12).glassCard()
                let items = byDay[anchor] ?? []
                if items.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        dayHeader(anchor)
                        Text(L.calendarDayEmpty).font(Theme.body(14)).foregroundStyle(Theme.textSecondary)
                    }
                } else {
                    daySection(anchor, items)
                }
            }
        }
    }

    private func daySection(_ day: Date, _ items: [CalendarEntry]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            dayHeader(day)
            GlassList(items: items) { entry in
                NavigationLink(value: entry.ref) { row(entry).contentShape(Rectangle()) }
                    .buttonStyle(.plain)
            }
        }
    }

    private func emptyCard(_ text: String) -> some View {
        HStack(spacing: 12) {
            IconBadge(icon: "calendar")
            Text(text).font(Theme.body(14)).foregroundStyle(Theme.textSecondary)
            Spacer(minLength: 0)
        }
        .padding(14)
        .glassCard(radius: 18)
    }

    /// Yeni bölüm bildirimi ve saati (cam kart).
    private var alertsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(isOn: $alerts) {
                Label(L.calendarAlertsTitle, systemImage: "bell")
            }
            .tint(Theme.accent)
            if alerts {
                DatePicker(selection: Binding(
                    get: { EpisodeAlerts.date(minutes: alertMinutes) },
                    set: { alertMinutes = EpisodeAlerts.minuteOfDay($0) }
                ), displayedComponents: .hourAndMinute) {
                    Label(L.episodeAlertsTime, systemImage: "clock")
                }
                .tint(Theme.accent)
            }
            Text(L.episodeAlertsHint).font(Theme.body(12)).foregroundStyle(Theme.textSecondary)
        }
        .labelStyle(BadgeLabelStyle())
        .font(Theme.body(15))
        .foregroundStyle(Theme.text)
        .padding(14)
        .glassCard(radius: 18)
    }

    private func move(_ delta: Int) {
        switch mode {
        case .agenda: anchor = calendar.date(byAdding: .day, value: delta * CalendarMath.agendaDays, to: anchor) ?? anchor
        case .week: anchor = calendar.date(byAdding: .weekOfYear, value: delta, to: anchor) ?? anchor
        case .month: anchor = calendar.date(byAdding: .month, value: delta, to: anchor) ?? anchor
        }
        if mode == .month, let start = calendar.dateInterval(of: .month, for: anchor)?.start {
            anchor = calendar.startOfDay(for: start)
        }
    }

    private func reload() async {
        entries = nil
        entries = await EpisodeCalendar.load(store, from: range.from, until: range.until)
    }

    private var rangeTitle: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "tr_TR")
        switch mode {
        case .agenda:
            f.setLocalizedDateFormatFromTemplate("d MMM")
            let last = calendar.date(byAdding: .day, value: CalendarMath.agendaDays - 1, to: anchor) ?? anchor
            return "\(f.string(from: anchor)) – \(f.string(from: last)) \(calendar.component(.year, from: last))"
        case .week:
            let days = CalendarMath.week(anchor, calendar: calendar)
            f.setLocalizedDateFormatFromTemplate("d MMM")
            let y = calendar.component(.year, from: days.last ?? anchor)
            return "\(f.string(from: days.first ?? anchor)) – \(f.string(from: days.last ?? anchor)) \(y)"
        case .month:
            f.dateFormat = "LLLL yyyy"
            let text = f.string(from: anchor)
            return text.prefix(1).uppercased(with: Locale(identifier: "tr_TR")) + text.dropFirst()
        }
    }

    private func dayHeader(_ day: Date) -> some View {
        let f = DateFormatter()
        f.locale = Locale(identifier: "tr_TR")
        f.dateFormat = "EEEE"
        let d = DateFormatter()
        d.locale = Locale(identifier: "tr_TR")
        d.dateFormat = "d MMMM"
        let today = calendar.isDateInToday(day)
        return HStack(spacing: 8) {
            Text(f.string(from: day).uppercaseTr).font(Theme.body(12).weight(.semibold)).foregroundStyle(today ? Theme.accent : Theme.textSecondary)
            Text(d.string(from: day)).font(Theme.mono(12)).foregroundStyle(Theme.textSecondary)
            if today { Text(L.calendarToday).font(Theme.body(12).weight(.semibold)).foregroundStyle(Theme.accent) }
            if calendar.isDateInTomorrow(day) { Text(L.calendarTomorrow).font(Theme.body(12).weight(.semibold)).foregroundStyle(Theme.text) }
        }
    }

    private func monthGrid(_ byDay: [Date: [CalendarEntry]]) -> some View {
        let cells = CalendarMath.monthGrid(anchor, calendar: calendar)
        let names = (1...7).map { WrappedText.weekdayName($0, short: true) }
        return VStack(spacing: 4) {
            HStack(spacing: 4) {
                ForEach(names, id: \.self) { n in
                    Text(n).font(Theme.body(11).weight(.medium)).foregroundStyle(Theme.textSecondary).frame(maxWidth: .infinity)
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
                ForEach(Array(cells.enumerated()), id: \.offset) { _, day in
                    if let day {
                        let count = byDay[day]?.count ?? 0
                        let selected = day == anchor
                        Button { anchor = day } label: {
                            VStack(spacing: 4) {
                                Text("\(calendar.component(.day, from: day))")
                                    .font(Theme.mono(13).weight(calendar.isDateInToday(day) ? .semibold : .regular))
                                    .foregroundStyle(calendar.isDateInToday(day) ? Theme.accent : Theme.text)
                                Circle().fill(count > 0 ? Theme.accent : .clear).frame(width: 5, height: 5)
                            }
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(selected ? Theme.accent.opacity(0.18) : Theme.glass, in: RoundedRectangle(cornerRadius: 10))
                            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(selected ? Theme.accent : Theme.hairline, lineWidth: selected ? 1.5 : 1))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(L.calendarCell(dayLabel(day), count))
                    } else {
                        Color.clear.frame(minHeight: 44)
                    }
                }
            }
        }
    }

    private func dayLabel(_ day: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "tr_TR")
        f.dateFormat = "d MMMM EEEE"
        return f.string(from: day)
    }

    private func row(_ entry: CalendarEntry) -> some View {
        let watched = store.watchedEpisodes(entry.ref.tmdbId).contains(EpisodeRef(season: entry.season, episode: entry.episode))
        return HStack(spacing: 12) {
            PosterImage(path: entry.ref.posterPath, title: entry.ref.title, size: "w154")
                .frame(width: PosterSize.thumb * 0.8, height: PosterSize.thumb * 1.2)
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.ref.title).font(Theme.body(15).weight(.semibold)).foregroundStyle(Theme.text).lineLimit(1)
                Text([episodeCode(entry.season, entry.episode), entry.name].compactMap { $0 }.joined(separator: " · "))
                    .font(Theme.mono(12))
                    .foregroundStyle(watched ? Theme.textSecondary : Theme.accent)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            if watched {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.accent).accessibilityLabel(L.watched)
            }
        }
    }
}
