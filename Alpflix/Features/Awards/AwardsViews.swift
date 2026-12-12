import SwiftUI

/// İzlenmiş yapımlar ("movie:1", "tv:2"): film izlendiyse, dizinin en az bir bölümü izlendiyse.
@MainActor
func watchedKeys(_ store: LibraryStore) -> Set<String> {
    Set(store.events.map { "\($0.type.rawValue):\($0.tmdbId)" })
}

/// Ödül arşivi (Android ile aynı): kurum seçilir; ödül avları, kategoriler ve yıllara göre kazanan/adaylar.
struct AwardsView: View {
    var initial: AwardBody = .oscar
    @Environment(LibraryStore.self) private var store
    private var awards = AwardsStore.shared
    @State private var body_: AwardBody?
    @State private var category: String?
    @State private var openHunt: String?

    init(initial: AwardBody = .oscar) { self.initial = initial }

    private var selectedBody: AwardBody { body_ ?? initial }

    var body: some View {
        let records = awards.records
        let watched = watchedKeys(store)
        let categories = Awards.categories(records, selectedBody)
        let chosen = category.flatMap { id in categories.contains { $0.awardId == id } ? id : nil } ?? categories.first?.awardId
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(AwardBody.allCases) { b in
                            chip(b.name, selected: b == selectedBody) {
                                body_ = b
                                category = nil
                                openHunt = nil
                            }
                        }
                    }
                    .padding(.horizontal, Theme.gutter)
                }
                status(records)
                let hunts = Awards.hunts(records, selectedBody, watched: watched)
                if !hunts.isEmpty {
                    SectionTitle(text: L.awardsHunts)
                    ForEach(hunts) { hunt in huntCard(hunt, watched: watched).padding(.horizontal, Theme.gutter) }
                }
                if !categories.isEmpty {
                    SectionTitle(text: L.awardsArchive)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(categories) { c in chip(c.label, selected: c.awardId == chosen) { category = c.awardId } }
                        }
                        .padding(.horizontal, Theme.gutter)
                    }
                    if let chosen {
                        ForEach(Awards.editions(records, awardId: chosen), id: \.year) { edition in
                            editionView(edition, watched: watched).padding(.horizontal, Theme.gutter)
                        }
                    }
                } else if !awards.running {
                    Text(L.awardsEmpty).font(Theme.body(14)).foregroundStyle(Theme.textSecondary).padding(.horizontal, Theme.gutter)
                }
                Text(L.awardsSource).font(Theme.body(11)).foregroundStyle(Theme.textSecondary).padding(.horizontal, Theme.gutter)
            }
            .padding(.vertical, 12)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(L.awardsTitle)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { awards.start(force: true) } label: { Image(systemName: "arrow.clockwise") }
                    .accessibilityLabel(L.awardsRefresh)
                    .disabled(awards.running)
            }
        }
        .task { awards.start() }
    }

    @ViewBuilder
    private func status(_ records: [AwardRecord]) -> some View {
        if awards.running {
            HStack(spacing: 8) {
                ProgressView().tint(Theme.accent)
                Text(records.isEmpty ? L.awardsLoading : L.awardsUpdating).font(Theme.body(13)).foregroundStyle(Theme.textSecondary)
            }
            .padding(.horizontal, Theme.gutter)
        } else if !awards.failed.isEmpty {
            Text(L.awardsFailed + " " + awards.failed.map(\.name).joined(separator: ", ")).font(Theme.body(13)).foregroundStyle(Theme.textSecondary)
                .padding(.horizontal, Theme.gutter)
        }
    }

    private func huntCard(_ hunt: AwardHunt, watched: Set<String>) -> some View {
        let title: String
        switch hunt.kind {
        case .allWinners: title = L.awardsHuntAll
        case .decadeWinners: title = L.awardsHuntDecade("\(hunt.decade ?? 0)s")
        case .recentNominees: title = L.awardsHuntRecent
        }
        return BentoTile(padding: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(Theme.body(15).weight(.semibold)).foregroundStyle(Theme.text)
                    Text(hunt.awardLabel).font(Theme.body(12)).foregroundStyle(Theme.textSecondary).lineLimit(1)
                }
                Spacer()
                Text("\(hunt.watched)/\(hunt.total)").font(Theme.mono(13)).foregroundStyle(hunt.done ? Theme.accent : Theme.textSecondary)
            }
            ProgressView(value: Double(hunt.watched), total: Double(max(1, hunt.total))).tint(Theme.accent)
            Button(openHunt == hunt.id ? L.awardsHideList : L.awardsShowList) { openHunt = openHunt == hunt.id ? nil : hunt.id }
                .font(Theme.body(13).weight(.semibold))
                .foregroundStyle(Theme.accent)
            if openHunt == hunt.id {
                ForEach(hunt.targets, id: \.key) { r in recordRow(r, watched: watched) }
            }
        }
    }

    private func editionView(_ e: AwardEdition, watched: Set<String>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(String(e.year)).font(Theme.mono(15).weight(.semibold)).foregroundStyle(Theme.text)
            ForEach(e.winners, id: \.key) { recordRow($0, watched: watched) }
            ForEach(e.nominees, id: \.key) { recordRow($0, watched: watched) }
        }
        .padding(.vertical, 4)
    }

    private func recordRow(_ r: AwardRecord, watched: Set<String>) -> some View {
        NavigationLink(value: r.ref) {
            HStack(spacing: 8) {
                Image(systemName: r.won ? "trophy.fill" : "circle")
                    .font(.system(size: r.won ? 12 : 6))
                    .foregroundStyle(r.won ? Theme.accent : Theme.textSecondary)
                    .frame(width: 16)
                Text(r.title).font(Theme.body(14).weight(r.won ? .semibold : .regular)).foregroundStyle(Theme.text).lineLimit(1)
                Spacer(minLength: 4)
                if watched.contains(r.key) {
                    Text(L.awardsWatched).font(Theme.body(11)).foregroundStyle(Theme.accent)
                }
                Text(r.won ? L.awardsWon : L.awardsNominated).font(Theme.body(11)).foregroundStyle(Theme.textSecondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func chip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(Theme.body(14))
                .lineLimit(1)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(selected ? Theme.accent : Theme.surfaceHigh, in: Capsule())
                .foregroundStyle(selected ? Theme.onAccent : Theme.text)
        }
        .buttonStyle(.plain)
    }
}

/// Ana sayfada ödül sezonu: sezonu süren kurumların en son törenindeki yapımlar (Android `AwardSeasonSection`).
struct AwardSeasonSection: View {
    @Environment(LibraryStore.self) private var store
    private var awards = AwardsStore.shared
    @State private var rows: [SeasonRow] = []

    struct SeasonRow: Identifiable {
        let body: AwardBody
        let year: Int
        let items: [MediaRef]
        let winners: Set<String>
        var id: AwardBody { body }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            ForEach(rows) { row in
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .lastTextBaseline) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L.awardSeasonCaption.uppercaseTr).font(Theme.body(11).weight(.semibold)).tracking(1).foregroundStyle(Theme.accent)
                            SectionTitle(text: L.awardSeasonTitle(row.body.name, row.year), inset: false)
                        }
                        Spacer()
                        NavigationLink(value: AwardsRoute(body: row.body)) {
                            Text(L.awardSeasonArchive).font(Theme.body(14).weight(.semibold)).foregroundStyle(Theme.accent)
                        }
                    }
                    .padding(.horizontal, Theme.gutter)
                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(alignment: .top, spacing: 12) {
                            ForEach(row.items) { ref in
                                NavigationLink(value: ref) {
                                    PosterCard(ref: ref, subtitle: row.winners.contains(ref.id) ? L.awardsWon : L.awardsNominated)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, Theme.gutter)
                    }
                }
            }
        }
        .task(id: awards.records.count) { await build() }
        .onAppear { awards.start() }
    }

    private func build() async {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        let lineups = Awards.activeSeasons(year: c.year ?? 2026, month: c.month ?? 1, day: c.day ?? 1).compactMap { season in
            Awards.seasonLineup(awards.records, season.body, ceremonyYear: season.year).map { (body: season.body, year: $0.year, items: Array($0.items.filter { !store.isHidden($0.ref) }.prefix(30))) }
        }
        var out: [SeasonRow] = []
        for lineup in lineups {
            // Tanınırlık: TMDB oyu çoktan aza (Android ile aynı); ayrıntı önbellekten.
            let ranked: [(MediaRef, Int)?] = await lineup.items.concurrentMap(limit: 4) { record in
                let type: MediaType = record.mediaType == "tv" ? .tv : .movie
                guard let d = try? await TMDBClient.shared.detail(type, record.tmdbId) else { return nil }
                var ref = d.ref(type)
                ref.title = record.title
                return (ref, d.voteCount ?? 0)
            }
            let items = ranked.compactMap { $0 }.sorted { $0.1 > $1.1 }.prefix(20).map(\.0)
            let winners = Set(lineup.items.filter(\.won).map(\.key))
            if !items.isEmpty { out.append(SeasonRow(body: lineup.body, year: lineup.year, items: Array(items), winners: winners)) }
        }
        rows = out
    }
}

/// Ödül arşivinin kurumu (ana sayfa ve yapım sayfasından).
struct AwardsRoute: Hashable {
    var body: AwardBody = .oscar
}

/// Yapım sayfasında ödüller: kazanılanlar önde (Android `TitleAwardsSection`).
struct TitleAwardsSection: View {
    let ref: MediaRef
    private var awards = AwardsStore.shared
    @State private var all = false

    init(ref: MediaRef) { self.ref = ref }

    private static let collapsed = 5

    var body: some View {
        let list = Awards.forTitle(awards.records, key: ref.id)
        if !list.isEmpty {
            let wins = list.filter(\.won).count
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(text: L.titleAwardsTitle, inset: false)
                Text(L.titleAwardsSummary(wins, list.count - wins)).font(Theme.mono(12)).foregroundStyle(Theme.textSecondary)
                ForEach(Array((all ? list : Array(list.prefix(Self.collapsed))).enumerated()), id: \.offset) { _, r in
                    NavigationLink(value: AwardsRoute(body: r.body)) {
                        HStack(spacing: 10) {
                            Image(systemName: r.won ? "trophy.fill" : "circle").font(.system(size: r.won ? 13 : 6))
                                .foregroundStyle(r.won ? Theme.accent : Theme.textSecondary).frame(width: 18)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(r.awardLabel).font(Theme.body(14).weight(r.won ? .semibold : .regular)).foregroundStyle(Theme.text).lineLimit(2)
                                Text([r.body.name, r.year.map(String.init), r.won ? L.awardsWon : L.awardsNominated].compactMap { $0 }.joined(separator: " · "))
                                    .font(Theme.body(12)).foregroundStyle(Theme.textSecondary)
                            }
                            Spacer(minLength: 0)
                        }
                    }
                    .buttonStyle(.plain)
                }
                if list.count > Self.collapsed {
                    Button(all ? L.titleAwardsLess : L.titleAwardsMore(list.count - Self.collapsed)) { all.toggle() }
                        .font(Theme.body(13).weight(.semibold)).foregroundStyle(Theme.accent)
                }
            }
            .onAppear { awards.start() }
        } else {
            Color.clear.frame(height: 0).onAppear { awards.start() }
        }
    }
}

/// Yapım sayfasında "Gerçek hikâyesi" (Android ile aynı): Wikidata'daki gerçek kişi, olay ya da kurum ve Vikipedi özeti.
struct TrueStorySection: View {
    let detail: TMDBDetail
    let type: MediaType
    @Environment(\.openURL) private var openURL
    @State private var subjects: [(subject: StorySubject, summary: WikiClient.Summary?)] = []
    @State private var confirmed = false

    var body: some View {
        Group {
            if confirmed && !subjects.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    SectionTitle(text: L.trueStoryTitle, inset: false)
                    Text(L.trueStorySubtitle).font(Theme.body(12)).foregroundStyle(Theme.textSecondary)
                    ForEach(Array(subjects.enumerated()), id: \.offset) { _, item in
                        BentoTile(padding: 14) {
                            HStack(alignment: .top, spacing: 12) {
                                if let thumb = item.summary?.thumbnail {
                                    RemoteImage(url: thumb) { $0.resizable().aspectRatio(contentMode: .fill) } placeholder: { Theme.surfaceHigh }
                                        .frame(width: PosterSize.mac(56), height: PosterSize.mac(56))
                                        .clipShape(RoundedRectangle(cornerRadius: 10))
                                }
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(kindLabel(item.subject.kind).uppercaseTr).font(Theme.body(10).weight(.semibold)).tracking(1).foregroundStyle(Theme.accent)
                                    Text(item.subject.label).font(Theme.body(16).weight(.semibold)).foregroundStyle(Theme.text)
                                    if let d = item.subject.description { Text(d).font(Theme.body(12)).foregroundStyle(Theme.textSecondary) }
                                }
                            }
                            if let s = item.summary {
                                Text(s.text).font(Theme.body(14)).foregroundStyle(Theme.text).lineLimit(6)
                                if let url = s.url {
                                    Button(L.trueStoryWikipedia) { openURL(url) }.font(Theme.body(12).weight(.semibold)).foregroundStyle(Theme.accent)
                                }
                            }
                        }
                    }
                }
            } else {
                Color.clear.frame(height: 0)
            }
        }
        .task(id: detail.id) { await load() }
    }

    private func kindLabel(_ kind: StoryKind) -> String {
        switch kind {
        case .person: return L.trueStoryPerson
        case .event: return L.trueStoryEvent
        case .organization: return L.trueStoryOrganization
        }
    }

    private func load() async {
        let keywords = detail.keywordNames
        let genres = (detail.genres ?? []).map(\.id)
        guard TrueStory.worthAsking(keywords: keywords, genreIds: genres),
              let data = await WikiClient.sparql(TrueStory.subjectsSparql(type: type, tmdbId: detail.id), timeout: 40) else { return }
        let facts = TrueStory.parse(data)
        confirmed = TrueStory.isBasedOnTrueStory(keywords) || facts.biopic || genres.contains(TrueStory.genreDocumentary)
        var out: [(subject: StorySubject, summary: WikiClient.Summary?)] = []
        for subject in facts.subjects {
            var summary: WikiClient.Summary?
            for article in subject.articles {
                if let s = await WikiClient.summary(lang: article.lang, title: article.title) { summary = s; break }
            }
            out.append((subject, summary))
        }
        subjects = out
    }
}
