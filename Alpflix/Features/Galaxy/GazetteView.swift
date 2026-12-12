import SwiftUI

/// Haftalık gazete (Android ile aynı): sayı numarası, manşet, rakamlarla hafta, görevler, haftanın klasiği, rozet köşesi,
/// önümüzdeki 7 gün ve son izlediklerine göre öneriler. Önceki/sonraki sayı.
struct GazetteView: View {
    @Environment(LibraryStore.self) private var store
    private var profiles = TitleProfiles.shared
    @State private var weekOffset = 0
    @State private var upcoming: [CalendarEntry] = []
    /// Bu hafta kazanılan rozetler (arka planda hesaplanır).
    @State private var newBadges: [String] = []

    private var calendar: Calendar { .current }

    var body: some View {
        let (watched, records) = TitleProfiles.watched(store)
        let facts = WatchFact.of(records, calendar: calendar)
        let thisWeek = CalendarMath.weekStart(Date(), calendar: calendar)
        let weekStart = calendar.date(byAdding: .day, value: 7 * weekOffset, to: thisWeek) ?? thisWeek
        let titles = store.titles.mapValues(\.ref)
        let summary = Gazette.summary(facts, weekStart: weekStart, titles: titles, calendar: calendar)
        let keys = Set(watched.map(\.key))
        let exclude = keys.union(store.titles.values.filter { store.isHidden($0.ref) }.map(\.ref.id))
        let recent = watched.sorted { $0.lastWatchedAt > $1.lastWatchedAt }.map(\.key)
        let recs = Gazette.recommendations(recentKeys: recent, profiles: profiles.profiles, exclude: exclude)
        let pool = profiles.profiles.values.flatMap(\.recommendations)
        let classic = Gazette.classic(pool, exclude: exclude, weekStart: weekStart)
        let weekId = WeeklyQuests.weekId(weekStart, calendar: calendar)
        let quests = WeeklyQuests.week(weekId, facts: facts)
        let streak = WeeklyQuests.streak(facts, today: Date(), calendar: calendar)
        let f = DateFormatter()
        f.locale = Locale(identifier: "tr_TR")
        f.setLocalizedDateFormatFromTemplate("d MMM")
        let end = calendar.date(byAdding: .day, value: 6, to: weekStart) ?? weekStart
        return ScrollView {
            VStack(alignment: .leading, spacing: Theme.tileGap) {
                // Gazete başlığı: ince çizgiler arasında iri ad.
                VStack(spacing: 6) {
                    Rectangle().fill(Theme.text).frame(height: 1)
                    Text(L.gazetteMasthead).font(Theme.display(36)).tracking(-1).foregroundStyle(Theme.text).frame(maxWidth: .infinity)
                    Text(L.gazetteIssue(summary.issue, f.string(from: weekStart), f.string(from: end))).font(Theme.mono(11)).foregroundStyle(Theme.textSecondary)
                    Rectangle().fill(Theme.text).frame(height: 1)
                }
                HStack {
                    Button { weekOffset -= 1 } label: { Label(L.gazettePrevious, systemImage: "chevron.left") }
                    Spacer()
                    if weekOffset < 0 { Button { weekOffset += 1 } label: { Label(L.gazetteNext, systemImage: "chevron.right") } }
                }
                .font(Theme.body(13)).foregroundStyle(Theme.accent)
                if let h = summary.headline {
                    NavigationLink(value: h.ref) {
                        BentoTile(padding: 16) {
                            Text((h.mediaType == "tv" ? L.gazetteHeadlineSeries : L.gazetteHeadlineMovie).uppercaseTr).font(Theme.body(11).weight(.semibold)).tracking(1).foregroundStyle(Theme.accent)
                            HStack(alignment: .top, spacing: 14) {
                                PosterImage(path: h.poster, title: h.title, size: "w342").frame(width: PosterSize.mac(110))
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(h.title).font(Theme.title(24)).foregroundStyle(Theme.text)
                                    Text(h.episodes > 0 ? L.gazetteHeadlineEpisodes(h.episodes, h.minutes / 60) : L.gazetteHeadlineMinutes(h.minutes / 60, h.minutes % 60))
                                        .font(Theme.mono(12)).foregroundStyle(Theme.textSecondary)
                                    let others = summary.top.dropFirst().map(\.title).filter { !$0.isEmpty }
                                    if !others.isEmpty { Text(L.gazetteAlso(others.joined(separator: ", "))).font(Theme.body(13)).foregroundStyle(Theme.textSecondary) }
                                }
                            }
                        }
                    }
                    .buttonStyle(.plain)
                } else {
                    BentoTile(padding: 16) {
                        Text(L.gazetteQuietTitle).font(Theme.title(20)).foregroundStyle(Theme.text)
                        Text(L.gazetteQuietBody).font(Theme.body(13)).foregroundStyle(Theme.textSecondary)
                    }
                }
                BentoTile(padding: 16) {
                    Text(L.gazetteNumbers).font(Theme.title(17)).foregroundStyle(Theme.text)
                    HStack(spacing: 10) {
                        number(durationText(minutes: summary.minutes), L.gazetteHours, accent: true)
                        number("\(summary.movies)", L.gazetteMovies)
                        number("\(summary.episodes)", L.gazetteEpisodes)
                        number("\(summary.activeDays)", L.gazetteActiveDays)
                    }
                    if let day = summary.busiestDay {
                        Text(busiestLine(day, minutes: summary.busiestMinutes)).font(Theme.body(12)).foregroundStyle(Theme.textSecondary)
                    }
                    if !summary.newCountries.isEmpty { Text(L.gazetteNewCountries(summary.newCountries.count)).font(Theme.body(12)).foregroundStyle(Theme.accent) }
                }
                BentoTile(padding: 16) {
                    HStack {
                        Text(L.gazetteQuests).font(Theme.title(17)).foregroundStyle(Theme.text)
                        Spacer()
                        Text("\(L.gazetteStreak): \(streak)").font(Theme.mono(12)).foregroundStyle(Theme.accent)
                    }
                    ForEach(Array(quests.enumerated()), id: \.offset) { _, q in
                        let text = L.questText(q.challenge.key, q.challenge.target)
                        Text(q.done ? L.gazetteQuestDone(text) : L.gazetteQuestOpen(text)).font(Theme.body(14)).foregroundStyle(q.done ? Theme.accent : Theme.text)
                    }
                }
                if let classic {
                    NavigationLink(value: classic.ref) {
                        BentoTile(padding: 16) {
                            Text(L.gazetteClassic).font(Theme.title(17)).foregroundStyle(Theme.text)
                            HStack(spacing: 12) {
                                PosterImage(path: classic.poster, title: classic.title, size: "w185").frame(width: PosterSize.mac(60))
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(classic.title).font(Theme.body(15).weight(.semibold)).foregroundStyle(Theme.text)
                                    if let y = classic.year { Text(String(y)).font(Theme.mono(12)).foregroundStyle(Theme.textSecondary) }
                                    Text(L.gazetteClassicBody).font(Theme.body(12)).foregroundStyle(Theme.textSecondary)
                                }
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
                if !newBadges.isEmpty {
                    BentoTile(padding: 16) {
                        Text(L.gazetteCorner).font(Theme.title(17)).foregroundStyle(Theme.text)
                        ForEach(newBadges, id: \.self) { Text(L.gazetteBadge($0)).font(Theme.body(14)).foregroundStyle(Theme.text) }
                    }
                }
                if weekOffset == 0 && !upcoming.isEmpty {
                    BentoTile(padding: 16) {
                        Text(L.gazetteUpcoming).font(Theme.title(17)).foregroundStyle(Theme.text)
                        ForEach(upcoming.prefix(6)) { e in
                            Text("\(e.ref.title) · \(episodeCode(e.season, e.episode))").font(Theme.body(13)).foregroundStyle(Theme.text).lineLimit(1)
                        }
                    }
                }
                if !recs.isEmpty {
                    Text(L.gazetteRecommendations).font(Theme.title(17)).foregroundStyle(Theme.text).padding(.top, 6)
                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(alignment: .top, spacing: 12) {
                            ForEach(recs, id: \.rec.key) { r in
                                NavigationLink(value: r.rec.ref) {
                                    PosterCard(ref: r.rec.ref, subtitle: L.gazetteBecause(r.because))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
            .padding(Theme.gutter)
            .frame(maxWidth: 900)
            .frame(maxWidth: .infinity)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(L.gazetteTitle)
        .onAppear { profiles.start(store) }
        .task(id: weekOffset) { await loadBadges() }
        .task {
            let today = calendar.startOfDay(for: Date())
            upcoming = await EpisodeCalendar.load(store, from: today, until: today.addingTimeInterval(7 * 86_400))
        }
    }

    /// "En yoğun gün: 12 Aralık Cuma · 3 sa 20 dk" (tek ifade derleyiciyi yoruyordu).
    private func busiestLine(_ day: Date, minutes: Int) -> String {
        let d = DateFormatter()
        d.locale = Locale(identifier: "tr_TR")
        d.dateFormat = "d MMMM EEEE"
        let date: String = d.string(from: day)
        let duration: String = durationText(minutes: minutes)
        return "\(L.gazetteBusiest): \(date) · \(duration)"
    }

    private func number(_ value: String, _ label: String, accent: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(Theme.mono(18).weight(.semibold)).foregroundStyle(accent ? Theme.accent : Theme.text).lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(Theme.body(11)).foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Bu hafta kazanılan rozetler (rozet köşesi).
    private func loadBadges() async {
        let records = TitleProfiles.watched(store).records
        let calendar = self.calendar
        let thisWeek = CalendarMath.weekStart(Date(), calendar: calendar)
        let weekStart = calendar.date(byAdding: .day, value: 7 * weekOffset, to: thisWeek) ?? thisWeek
        let end = calendar.date(byAdding: .day, value: 7, to: weekStart) ?? weekStart
        let names = await Task.detached(priority: .utility) { () -> [String] in
            let facts = WatchFact.of(records, calendar: calendar)
            return Badges.evaluate(facts).filter { ($0.earnedAt.map { $0 >= weekStart && $0 < end }) ?? false }.prefix(5).map { b in
                let name = L.badgeTitles[b.family.key] ?? L.badgeUnknown
                return b.family.tiers.count > 1 ? "\(name) \(Badges.roman(b.tier))" : name
            }
        }.value
        newBadges = names
    }
}
