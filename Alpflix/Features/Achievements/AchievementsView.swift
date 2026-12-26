import SwiftUI

/// Başarımlar verisi: izleme kayıtları + yapım bilgileri (eksikler TMDB'den tamamlanır), hesap arka planda.
@MainActor
@Observable
final class AchievementsModel {
    var badges: [BadgeProgress] = []
    var quests: [ChallengeState] = []
    var streak = 0
    var bingo: Bingo.Card?
    var filling = false
    var loaded = false
    /// Açılışta görülmüş kademeler ("Yeni" işareti; ekran açılınca hepsi görüldü sayılır).
    @ObservationIgnored private(set) var seen: Set<String> = []

    func load(_ store: LibraryStore) async {
        seen = Set(UserDefaults.standard.stringArray(forKey: SettingsKeys.achievementsSeen) ?? [])
        await compute(store)
        // Başarımlar için eksik bilgiler (tür kimliği, ülke, dil, yıl): en çok 120 yapım.
        var keys: [(MediaType, Int)] = []
        var done = Set<String>()
        for e in store.events.reversed() {
            let key = "\(e.type.rawValue):\(e.tmdbId)"
            guard e.tmdbId > 0, done.insert(key).inserted, store.facts(key)?.isComplete != true else { continue }
            keys.append((e.type, e.tmdbId))
        }
        if !keys.isEmpty {
            filling = true
            let found: [(String, TitleFacts)?] = await Array(keys.prefix(120)).concurrentMap(limit: 6) { pair in
                guard let d = try? await TMDBClient.shared.detail(pair.0, pair.1) else { return nil }
                return ("\(pair.0.rawValue):\(pair.1)", TitleFacts.of(d, pair.0))
            }
            for case let (key, facts)? in found { store.setFacts(key, facts) }
            filling = false
            await compute(store)
        }
        UserDefaults.standard.set(badges.filter(\.earned).map(\.id), forKey: SettingsKeys.achievementsSeen)
    }

    private func compute(_ store: LibraryStore) async {
        let records = store.events.map { e -> AchievementRecord in
            let f = store.facts("\(e.type.rawValue):\(e.tmdbId)")
            let minutes = f?.minutes ?? (e.type == .movie ? 105 : 42)
            return AchievementRecord(
                tmdbId: e.tmdbId, type: e.type, season: e.season, episode: e.episode, watchedAt: e.watchedAt,
                minutes: minutes, year: f?.year, runtime: e.type == .movie ? f?.minutes : nil,
                genreIds: f?.genreIds ?? [], countries: f?.countries ?? [], language: f?.language
            )
        }
        let completed = Set(store.titles.values.filter { $0.ref.type == .tv && $0.status == .COMPLETED }.map(\.ref.tmdbId))
        let calendar = Calendar.current
        let now = Date()
        let result = await Task.detached(priority: .userInitiated) { () -> ([BadgeProgress], [ChallengeState], Int, Bingo.Card) in
            let facts = WatchFact.of(records, calendar: calendar)
            let badges = Badges.evaluate(facts, context: BadgeContext(completedSeries: completed))
            let quests = WeeklyQuests.week(WeeklyQuests.weekId(now, calendar: calendar), facts: facts)
            let streak = WeeklyQuests.streak(facts, today: now, calendar: calendar)
            let c = calendar.dateComponents([.year, .month], from: now)
            let bingo = Bingo.card(year: c.year ?? 2026, month: c.month ?? 1, facts: facts)
            return (badges, quests, streak, bingo)
        }.value
        badges = result.0
        quests = result.1
        streak = result.2
        bingo = result.3
        loaded = true
    }
}

/// Ayarlar > İstatistikler > Başarılar (Android ile aynı): özet, haftalık görevler ve seri, ayın bingosu, rozetler.
struct AchievementsView: View {
    @Environment(LibraryStore.self) private var store
    @State private var model = AchievementsModel()
    @State private var scope: BadgeScope = .movie

    private struct Family: Identifiable {
        let key: String
        let scope: BadgeScope
        let tiers: [BadgeProgress]
        let isNew: Bool
        var id: String { key }
        var earnedTiers: Int { tiers.filter(\.earned).count }
        var current: BadgeProgress? { tiers.last(where: \.earned) }
        var next: BadgeProgress? { tiers.first { !$0.earned } }
    }

    private var families: [Family] {
        var order: [String] = []
        var groups: [String: [BadgeProgress]] = [:]
        for b in model.badges {
            if groups[b.family.key] == nil { order.append(b.family.key) }
            groups[b.family.key, default: []].append(b)
        }
        return order.map { key in
            let tiers = groups[key] ?? []
            return Family(key: key, scope: tiers[0].family.scope, tiers: tiers, isNew: tiers.contains { $0.earned && !model.seen.contains($0.id) })
        }
    }

    var body: some View {
        ScrollView {
            if model.loaded {
                VStack(alignment: .leading, spacing: Theme.tileGap) {
                    PageHeader(title: L.achievementsTitle).padding(.horizontal, -Theme.gutter).padding(.top, 4)
                    summary
                    if model.filling {
                        HStack(spacing: 8) {
                            ProgressView().tint(Theme.accent)
                            Text(L.achievementsFilling).font(Theme.body(12)).foregroundStyle(Theme.textSecondary)
                        }
                    }
                    quests
                    if let card = model.bingo { BingoCardView(card: card) }
                    scopePicker
                    let shown = families.filter { $0.scope == scope }
                        .sorted { ($0.isNew ? 1 : 0, $0.earnedTiers > 0 ? 1 : 0) > ($1.isNew ? 1 : 0, $1.earnedTiers > 0 ? 1 : 0) }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: Theme.tileGap)], spacing: Theme.tileGap) {
                        ForEach(shown) { familyCard($0) }
                    }
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.vertical, 12)
                .frame(maxWidth: 1100)
                .frame(maxWidth: .infinity)
            } else {
                ProgressView().tint(Theme.accent).padding(.top, 60)
            }
        }
        .glassPage(L.achievementsTitle)
        .task { await model.load(store) }
    }

    private var summary: some View {
        HStack(alignment: .lastTextBaseline, spacing: 32) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(model.badges.filter(\.earned).count)").font(Theme.mono(32).weight(.semibold)).foregroundStyle(Theme.accent)
                Text(L.achievementsEarned(model.badges.count)).font(Theme.body(14)).foregroundStyle(Theme.text)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("\(model.streak)").font(Theme.mono(32).weight(.semibold)).foregroundStyle(Theme.accent)
                Text(L.achievementsWeeklyStreak).font(Theme.body(14)).foregroundStyle(Theme.text)
            }
        }
    }

    private var quests: some View {
        let sunday = Calendar.current.date(byAdding: .day, value: 6, to: CalendarMath.weekStart(Date(), calendar: .current)) ?? Date()
        let f = DateFormatter()
        f.locale = Locale(identifier: "tr_TR")
        f.dateFormat = "d MMMM"
        return BentoTile(padding: 16) {
            Text(L.questsTitle).font(Theme.title(19)).foregroundStyle(Theme.text)
            Text(L.questsNote(f.string(from: sunday))).font(Theme.body(12)).foregroundStyle(Theme.textSecondary)
            ForEach(Array(model.quests.enumerated()), id: \.offset) { _, q in
                HStack(spacing: 12) {
                    Image(systemName: q.done ? "checkmark.circle.fill" : "trophy")
                        .foregroundStyle(q.done ? Theme.accent : Theme.textSecondary)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(L.questText(q.challenge.key, q.challenge.target)).font(Theme.body(15)).foregroundStyle(Theme.text)
                        if q.challenge.target > 1 {
                            ProgressView(value: Double(q.shown), total: Double(q.challenge.target)).tint(Theme.accent)
                        }
                    }
                    Spacer(minLength: 8)
                    Text("\(q.shown)/\(q.challenge.target)").font(Theme.mono(12)).foregroundStyle(Theme.textSecondary)
                }
            }
        }
    }

    private var scopePicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(BadgeScope.allCases, id: \.self) { s in
                    let list = families.filter { $0.scope == s }
                    let label = L.achievementsScope(name(s), list.reduce(0) { $0 + $1.earnedTiers }, list.reduce(0) { $0 + $1.tiers.count })
                    Button { scope = s } label: {
                        Text(label)
                            .font(Theme.body(14).weight(scope == s ? .semibold : .regular))
                            .padding(.horizontal, 16).frame(minHeight: 40)
                            .background(scope == s ? Theme.accent : Theme.glass, in: Capsule())
                            .overlay(Capsule().strokeBorder(scope == s ? Color.clear : Color.white.opacity(0.12), lineWidth: 1))
                            .foregroundStyle(scope == s ? Theme.onAccent : Theme.text)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.top, 12)
    }

    private func name(_ s: BadgeScope) -> String {
        switch s {
        case .movie: return L.achievementsScopeMovies
        case .series: return L.achievementsScopeSeries
        case .both: return L.achievementsScopeBoth
        }
    }

    private func familyCard(_ family: Family) -> some View {
        let earned = family.current != nil
        let title = L.badgeTitles[family.key] ?? L.badgeUnknown
        let shownTitle = family.current.map { family.tiers.count > 1 ? "\(title) \(Badges.roman($0.tier))" : title } ?? title
        let target = family.next ?? family.current
        return HStack(alignment: .top, spacing: 14) {
            Image(systemName: family.scope == .movie ? "film" : (family.scope == .series ? "tv" : "rosette"))
                .font(.system(size: Theme.s(18)))
                .foregroundStyle(earned ? Theme.onAccent : Theme.textSecondary)
                .frame(width: 44, height: 44)
                .background(earned ? Theme.accent : Theme.glassHigh, in: Circle())
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(shownTitle).font(Theme.body(16).weight(.semibold)).foregroundStyle(Theme.text)
                    if family.isNew {
                        Text(L.achievementsNew).font(Theme.body(11).weight(.semibold))
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Theme.success, in: RoundedRectangle(cornerRadius: 4))
                            .foregroundStyle(Theme.background)
                    }
                }
                if let target {
                    Text(L.badgeDescription(family.key, target.target)).font(Theme.body(13)).foregroundStyle(Theme.textSecondary)
                }
                if let next = family.next {
                    HStack(spacing: 8) {
                        ProgressView(value: next.fraction).tint(Theme.accent)
                        Text("\(min(next.value, next.target))/\(next.target)").font(Theme.mono(11)).foregroundStyle(Theme.textSecondary)
                    }
                } else {
                    Text(L.achievementsAllTiers).font(Theme.body(12).weight(.semibold)).foregroundStyle(Theme.accent)
                }
                if let at = family.current?.earnedAt {
                    Text(L.achievementsEarnedOn(at.formatted(.dateTime.day().month(.wide).year().locale(Locale(identifier: "tr_TR")))))
                        .font(Theme.body(11)).foregroundStyle(Theme.textSecondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.tile, in: RoundedRectangle(cornerRadius: Theme.tileRadius))
        .overlay(GlassBorder())
    }
}

/// Ayın bingo kartı (5×5, ortası serbest).
struct BingoCardView: View {
    let card: Bingo.Card

    var body: some View {
        BentoTile(padding: 16) {
            Text(L.bingoTitle(WrappedText.monthName(card.month))).font(Theme.title(19)).foregroundStyle(Theme.text)
            Text(card.full ? L.bingoFull : L.bingoProgress(card.lines, card.markedCount))
                .font(Theme.mono(12)).foregroundStyle(card.full ? Theme.accent : Theme.textSecondary)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: Bingo.size), spacing: 6) {
                ForEach(0..<(Bingo.size * Bingo.size), id: \.self) { i in
                    let marked = card.marked(i)
                    let text = card.squares[i].map { L.bingoTexts[$0.challenge.key] ?? L.badgeUnknown } ?? L.bingoFree
                    Text(text)
                        .font(Theme.body(10).weight(marked ? .semibold : .regular))
                        .multilineTextAlignment(.center)
                        .minimumScaleFactor(0.7)
                        .foregroundStyle(marked ? Theme.onAccent : Theme.text)
                        .padding(4)
                        .frame(maxWidth: .infinity, minHeight: 58)
                        .background(marked ? Theme.accent : Theme.glassHigh, in: RoundedRectangle(cornerRadius: 8))
                }
            }
            .frame(maxWidth: 520)
        }
    }
}

/// Eleme turnuvası (Android ile aynı): İzleyeceklerimden rastgele 4/8/16 yapım ikişer karşılaşır; kazanan akşamın seçimi.
struct TournamentView: View {
    @Environment(LibraryStore.self) private var store
    @State private var mediaType: MediaType?
    @State private var size = 8
    @State private var tournament: Tournament<MediaRef>?

    private var candidates: [MediaRef] {
        store.titles.values
            .filter { $0.status == .PLAN_TO_WATCH && (mediaType == nil || $0.ref.type == mediaType) }
            .sorted { $0.addedAt > $1.addedAt }
            .map(\.ref)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                PageHeader(title: L.tournamentTitle).padding(.horizontal, -Theme.gutter)
                if let t = tournament {
                    if let winner = t.winner {
                        winnerView(winner)
                    } else if let m = t.match {
                        Text(t.isFinal ? L.tournamentFinal : L.tournamentRound(t.round)).font(Theme.title(22)).foregroundStyle(Theme.text)
                        Text(L.tournamentPick).font(Theme.body(15)).foregroundStyle(Theme.textSecondary)
                        HStack(alignment: .top, spacing: 14) {
                            contender(m.0)
                            contender(m.1)
                        }
                        .frame(maxWidth: 560)
                    }
                } else {
                    setup
                }
            }
            .padding(Theme.gutter)
            .frame(maxWidth: .infinity)
        }
        .glassPage(L.tournamentTitle)
    }

    private var setup: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(L.tournamentIntro).font(Theme.body(15)).foregroundStyle(Theme.textSecondary)
            Picker("", selection: $mediaType) {
                Text(L.tournamentAll).tag(MediaType?.none)
                Text(L.movies).tag(MediaType?.some(.movie))
                Text(L.series).tag(MediaType?.some(.tv))
            }
            .pickerStyle(.segmented)
            Picker("", selection: $size) {
                ForEach([4, 8, 16], id: \.self) { Text(L.tournamentSize($0)).tag($0) }
            }
            .pickerStyle(.segmented)
            if candidates.count < 2 {
                Text(L.tournamentNotEnough).font(Theme.title(18)).foregroundStyle(Theme.text)
                Text(L.tournamentNotEnoughBody).font(Theme.body(14)).foregroundStyle(Theme.textSecondary)
            } else {
                Text(L.tournamentAvailable(candidates.count)).font(Theme.body(13)).foregroundStyle(Theme.textSecondary)
                Button {
                    let picked = Array(candidates.shuffled().prefix(size))
                    tournament = Tournament.start(picked)
                } label: {
                    Text(L.tournamentStart).font(Theme.body(16).weight(.semibold))
                        .frame(maxWidth: .infinity).padding(.vertical, 12)
                        .background(Theme.accent, in: Capsule()).foregroundStyle(Theme.onAccent)
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: 560)
    }

    private func contender(_ ref: MediaRef) -> some View {
        Button { tournament = tournament?.choose(ref) } label: {
            VStack(spacing: 8) {
                PosterImage(path: ref.posterPath, title: ref.title, size: "w500")
                Text(ref.title).font(Theme.body(15).weight(.semibold)).foregroundStyle(Theme.text).multilineTextAlignment(.center).lineLimit(2)
            }
        }
        .buttonStyle(.plain)
        .hoverEffect(.lift)
    }

    private func winnerView(_ ref: MediaRef) -> some View {
        VStack(spacing: 14) {
            Text(L.tournamentWinner).font(Theme.title(24)).foregroundStyle(Theme.accent)
            NavigationLink(value: ref) {
                PosterImage(path: ref.posterPath, title: ref.title, size: "w500").frame(width: 220)
            }
            .buttonStyle(.plain)
            Text(ref.title).font(Theme.title(20)).foregroundStyle(Theme.text).multilineTextAlignment(.center)
            Button(L.tournamentAgain) { tournament = nil }.foregroundStyle(Theme.accent)
        }
    }
}
