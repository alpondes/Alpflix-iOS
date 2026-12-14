import SwiftUI

/// Tür adları (galaksi kümeleri, albümler): TMDB'den bir kez.
@MainActor
@Observable
final class GenreNames {
    static let shared = GenreNames()
    private(set) var names: [Int: String] = [:]
    @ObservationIgnored private var loading = false

    func load() async {
        guard names.isEmpty, !loading else { return }
        loading = true
        defer { loading = false }
        let movie = (try? await TMDBClient.shared.genres(.movie)) ?? []
        let tv = (try? await TMDBClient.shared.genres(.tv)) ?? []
        names = Dictionary((movie + tv).map { ($0.id, $0.name) }, uniquingKeysWith: { a, _ in a })
    }
}

/// Seferler (cihazda saklanır).
enum ExpeditionStore {
    static var all: [Expedition] {
        get {
            guard let data = UserDefaults.standard.data(forKey: SettingsKeys.expeditions),
                  let list = try? JSONDecoder().decode([Expedition].self, from: data) else { return [] }
            return list
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) { UserDefaults.standard.set(data, forKey: SettingsKeys.expeditions) }
        }
    }
}

/// Sinema galaksisi (Android ile aynı): türler kümeler, yapımlar yıldızlar, sisli yıldızlar izlediklerinin önerdiği ama
/// izlemediğin yapımlar; ortak yönetmen/oyuncu takımyıldızları. Sürükle, iki parmakla yakınlaştır, yıldıza dokun.
struct GalaxyView: View {
    @Environment(LibraryStore.self) private var store
    private var profiles = TitleProfiles.shared
    private var genres = GenreNames.shared
    @State private var map: GalaxyMap?
    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero
    @State private var selected: Star?
    @State private var expeditionsOpen = false
    @State private var expeditions = ExpeditionStore.all
    @State private var notice: String?

    var body: some View {
        VStack(spacing: 0) {
            if let map, !map.stars.isEmpty {
                header(map)
                GeometryReader { geo in canvas(map, size: geo.size) }
            } else if map != nil {
                VStack(spacing: 8) {
                    Text(L.galaxyEmpty).font(Theme.title(20)).foregroundStyle(Theme.text)
                    Text(L.galaxyEmptyBody).font(Theme.body(14)).foregroundStyle(Theme.textSecondary).multilineTextAlignment(.center)
                }
                .padding(32)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ProgressView().tint(Theme.accent).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(Color(red: 0.03, green: 0.03, blue: 0.04).ignoresSafeArea())
        .navigationTitle(L.galaxyTitle)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { expeditionsOpen = true } label: { Label(L.expeditionsTitle, systemImage: "flag") }
                    .disabled(map == nil)
            }
        }
        .sheet(item: $selected) { star in starSheet(star).presentationDetents([.medium]) }
        .sheet(isPresented: $expeditionsOpen) { expeditionsSheet }
        .alert(notice ?? "", isPresented: Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })) { Button(L.ok, role: .cancel) {} }
        .task { await genres.load() }
        .task(id: profiles.profiles.count) { rebuild() }
        .onAppear { profiles.start(store) }
    }

    private func rebuild() {
        let watched = TitleProfiles.watched(store).titles
        let built = Galaxy.build(watched, profiles.profiles)
        map = built
        // Biten seferler.
        let keys = Set(watched.map(\.key))
        let done = Expeditions.newlyCompleted(expeditions, watched: keys, now: Date())
        if !done.isEmpty {
            expeditions = expeditions.map { e in done.first { $0.id == e.id } ?? e }
            ExpeditionStore.all = expeditions
            notice = L.expeditionCompleted
        }
    }

    private func header(_ map: GalaxyMap) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(L.galaxySubtitle(Int((map.explored * 100).rounded()), map.stars.count, map.constellations.count))
                .font(Theme.mono(12)).foregroundStyle(Theme.textSecondary)
            if let p = profiles.progress {
                Text(L.galaxyProgress(p.done, p.total)).font(Theme.body(11)).foregroundStyle(Theme.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Theme.gutter)
        .padding(.vertical, 8)
    }

    private func canvas(_ map: GalaxyMap, size: CGSize) -> some View {
        let fit = min(size.width, size.height) / CGFloat(max(map.extent * 2.2, 1))
        let k = fit * scale
        let center = CGPoint(x: size.width / 2 + offset.width, y: size.height / 2 + offset.height)
        func point(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: center.x + CGFloat(x) * k, y: center.y + CGFloat(y) * k) }
        return Canvas { context, _ in
            // Kümeler: hafif bulutsu ve tür adı.
            for c in map.clusters {
                let p = point(c.x, c.y)
                let r = CGFloat(c.radius) * k
                context.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)), with: .color(Theme.accent.opacity(0.05)))
                if let g = c.genre, let name = genres.names[g], r > 24 {
                    context.draw(Text(name).font(Theme.body(11)).foregroundColor(Theme.textSecondary), at: CGPoint(x: p.x, y: p.y - r - 8))
                }
            }
            // Takımyıldızlar.
            for c in map.constellations where c.stars.count > 1 {
                var path = Path()
                for (i, index) in c.stars.enumerated() {
                    let s = map.stars[index]
                    if i == 0 { path.move(to: point(s.x, s.y)) } else { path.addLine(to: point(s.x, s.y)) }
                }
                context.stroke(path, with: .color((c.director ? Theme.accent : Theme.text).opacity(0.18)), lineWidth: 0.8)
            }
            // Yıldızlar.
            for s in map.stars {
                let p = point(s.x, s.y)
                let r = max(1.2, CGFloat(s.radius) * min(k, 2.5))
                let rect = CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)
                if s.fog {
                    context.stroke(Path(ellipseIn: rect), with: .color(Theme.textSecondary.opacity(0.5)), lineWidth: 0.7)
                } else {
                    context.fill(Path(ellipseIn: rect.insetBy(dx: -r, dy: -r)), with: .color(Theme.accent.opacity(0.12)))
                    context.fill(Path(ellipseIn: rect), with: .color(Color(red: 1, green: 0.93, blue: 0.85)))
                }
            }
        }
        .contentShape(Rectangle())
        .gesture(
            SimultaneousGesture(
                DragGesture()
                    .onChanged { v in offset = CGSize(width: lastOffset.width + v.translation.width, height: lastOffset.height + v.translation.height) }
                    .onEnded { _ in lastOffset = offset },
                MagnifyGesture()
                    .onChanged { v in scale = min(max(lastScale * v.magnification, 0.5), 12) }
                    .onEnded { _ in lastScale = scale }
            )
        )
        .onTapGesture { location in
            let x = Double((location.x - center.x) / k)
            let y = Double((location.y - center.y) / k)
            if let index = Galaxy.starAt(map, x: x, y: y, maxDistance: Double(18 / k)) { selected = map.stars[index] }
        }
        .accessibilityLabel(L.galaxyTitle)
    }

    private func starSheet(_ star: Star) -> some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 14) {
                    PosterImage(path: star.poster, title: star.title, size: "w185").frame(width: PosterSize.mac(90))
                    VStack(alignment: .leading, spacing: 6) {
                        Text(star.title).font(Theme.title(20)).foregroundStyle(Theme.text)
                        if let y = star.year { Text(String(y)).font(Theme.mono(12)).foregroundStyle(Theme.textSecondary) }
                        Text(star.fog ? L.galaxyFogStar(star.links) : L.galaxyWatchedStar).font(Theme.body(13)).foregroundStyle(star.fog ? Theme.textSecondary : Theme.accent)
                        let names = map?.constellations.filter { c in c.stars.contains { map?.stars[$0].key == star.key } }.map(\.name) ?? []
                        if !names.isEmpty { Text(L.galaxyConstellations(names.prefix(4).joined(separator: ", "))).font(Theme.body(12)).foregroundStyle(Theme.textSecondary) }
                    }
                }
                NavigationLink(value: star.ref) {
                    Text(L.movieDetails).font(Theme.body(15).weight(.semibold)).frame(maxWidth: .infinity).padding(.vertical, 11)
                        .background(Theme.accent, in: Capsule()).foregroundStyle(Theme.onAccent)
                }
                .buttonStyle(.plain)
                Spacer()
            }
            .padding(20)
            .background(Theme.background.ignoresSafeArea())
            .navigationDestination(for: MediaRef.self) { DetailView(ref: $0) }
        }
        .environment(store)
    }

    private var expeditionsSheet: some View {
        let watched = Set(TitleProfiles.watched(store).titles.map(\.key))
        let active = expeditions.filter { $0.completedAt == nil }
        let completed = expeditions.filter { $0.completedAt != nil }
        let available = map.map { Expeditions.available($0, taken: expeditions) } ?? []
        return NavigationStack {
            List {
                Section { Text(L.expeditionsIntro).font(Theme.body(13)).foregroundStyle(Theme.textSecondary) }
                Section(L.expeditionsActive(active.count, Expeditions.maxActive)) {
                    if active.isEmpty { Text(L.expeditionsNoneActive).font(Theme.body(14)).foregroundStyle(Theme.textSecondary) }
                    ForEach(active) { e in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(title(e)).font(Theme.body(15).weight(.semibold))
                            Text(goal(e)).font(Theme.body(12)).foregroundStyle(Theme.textSecondary)
                            ProgressView(value: Double(e.progress(watched)), total: Double(e.required)).tint(Theme.accent)
                            Button(L.expeditionsAbandon, role: .destructive) {
                                expeditions.removeAll { $0.id == e.id }
                                ExpeditionStore.all = expeditions
                            }
                            .font(Theme.body(12))
                        }
                    }
                }
                if active.count < Expeditions.maxActive && !available.isEmpty {
                    Section(L.expeditionsAvailable) {
                        ForEach(available.prefix(10)) { e in
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(title(e)).font(Theme.body(15))
                                    Text(goal(e)).font(Theme.body(12)).foregroundStyle(Theme.textSecondary)
                                }
                                Spacer()
                                Button(L.expeditionsStart) { Task { await start(e) } }.foregroundStyle(Theme.accent)
                            }
                        }
                    }
                }
                if !completed.isEmpty {
                    Section(L.cardsCount(completed.count)) {
                        ForEach(completed) { e in Label(title(e), systemImage: "flag.checkered").font(Theme.body(14)) }
                    }
                }
            }
            .navigationTitle(L.expeditionsTitle)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(L.ok) { expeditionsOpen = false } } }
        }
        .preferredColorScheme(.dark)
    }

    private func title(_ e: Expedition) -> String {
        switch e.kind {
        case .nebula: return L.expeditionNebula(genres.names[e.subjectId] ?? e.subject)
        case .brightStar: return L.expeditionStar(e.subject)
        case .constellation: return L.expeditionConstellation(e.subject)
        }
    }

    private func goal(_ e: Expedition) -> String {
        switch e.kind {
        case .nebula: return L.expeditionNebulaGoal(e.required)
        case .brightStar: return L.expeditionStarGoal
        case .constellation: return L.expeditionConstellationGoal
        }
    }

    /// Takımyıldız seferinin hedefleri yönetmenin izlenmemiş filmlerinden doldurulur.
    private func start(_ e: Expedition) async {
        var e = e
        e.startedAt = Date()
        if e.kind == .constellation {
            let watched = Set(TitleProfiles.watched(store).titles.map(\.key))
            let person = try? await TMDBClient.shared.person(e.subjectId)
            let films = (person?.combinedCredits?.crew ?? []).filter { $0.job == "Director" }.compactMap { $0.ref }.map(\.id)
            e.targets = films.filter { !watched.contains($0) }
            guard !e.targets.isEmpty else { notice = L.expeditionCannotStart; return }
        }
        expeditions.append(e)
        ExpeditionStore.all = expeditions
    }
}

extension Star: Identifiable {}

/// Sinema kartları (Android ile aynı): koleksiyon, albümler ve haftanın paketi.
struct CardsView: View {
    @Environment(LibraryStore.self) private var store
    private var profiles = TitleProfiles.shared
    private var genres = GenreNames.shared
    @State private var tab = 0

    var body: some View {
        let watched = TitleProfiles.watched(store).titles
        let cards = Cards.collection(watched, profiles.profiles)
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Picker("", selection: $tab) {
                    Text(L.cardsTabCollection).tag(0)
                    Text(L.cardsTabAlbums).tag(1)
                    Text(L.cardsTabPack).tag(2)
                }
                .pickerStyle(.segmented)
                if let p = profiles.progress { Text(L.cardsProgress(p.done, p.total)).font(Theme.body(11)).foregroundStyle(Theme.textSecondary) }
                if cards.isEmpty {
                    Text(L.cardsEmpty).font(Theme.title(20)).foregroundStyle(Theme.text)
                    Text(L.cardsEmptyBody).font(Theme.body(14)).foregroundStyle(Theme.textSecondary)
                } else {
                    switch tab {
                    case 0:
                        Text(L.cardsCount(cards.count)).font(Theme.mono(12)).foregroundStyle(Theme.textSecondary)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: PosterSize.mac(104)), spacing: 12)], spacing: 14) {
                            ForEach(cards.reversed()) { card in
                                NavigationLink(value: card.ref) { cardView(card) }.buttonStyle(.plain)
                            }
                        }
                    case 1:
                        ForEach(Cards.albums(cards)) { album in albumView(album) }
                    default:
                        packView(watched: watched)
                    }
                }
            }
            .padding(Theme.gutter)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(L.cardsTitle)
        .task { await genres.load() }
        .onAppear { profiles.start(store) }
    }

    private func rarityColor(_ r: Rarity) -> Color {
        switch r {
        case .common: return Theme.textSecondary
        case .uncommon: return Theme.success
        case .rare: return Color(red: 0.43, green: 0.66, blue: 1)
        case .epic: return Color(red: 0.69, green: 0.49, blue: 1)
        case .legendary: return Theme.accent
        }
    }

    private func rarityName(_ r: Rarity) -> String {
        [L.rarityCommon, L.rarityUncommon, L.rarityRare, L.rarityEpic, L.rarityLegendary][r.rawValue]
    }

    private func cardView(_ card: CinemaCard) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            PosterImage(path: card.poster, title: card.title, size: "w342")
                .overlay(RoundedRectangle(cornerRadius: Theme.posterRadius).strokeBorder(rarityColor(card.rarity), lineWidth: card.rarity == .common ? 1 : 2))
                .overlay(alignment: .topLeading) {
                    Text("#\(card.number)").font(Theme.mono(10).weight(.semibold)).padding(.horizontal, 5).padding(.vertical, 2)
                        .background(Theme.background.opacity(0.8), in: Capsule()).foregroundStyle(Theme.text).padding(5)
                }
                .overlay(alignment: .topTrailing) {
                    if card.shiny {
                        Image(systemName: "sparkles").font(.system(size: Theme.s(11))).padding(5).background(Theme.accent, in: Circle())
                            .foregroundStyle(Theme.onAccent).padding(5).accessibilityLabel(L.cardsShiny)
                    }
                }
            Text(card.title).font(Theme.body(12).weight(.semibold)).foregroundStyle(Theme.text).lineLimit(1)
            Text(rarityName(card.rarity)).font(Theme.body(11)).foregroundStyle(rarityColor(card.rarity))
        }
    }

    private func albumView(_ album: CardAlbum) -> some View {
        let name: String
        switch album.kind {
        case .decade: name = "\(album.key)s"
        case .genre: name = Int(album.key).flatMap { genres.names[$0] } ?? album.key
        case .country: name = Locale(identifier: "tr_TR").localizedString(forRegionCode: album.key) ?? album.key
        }
        return BentoTile(padding: 14) {
            HStack {
                Text(name).font(Theme.body(16).weight(.semibold)).foregroundStyle(Theme.text)
                Spacer()
                Text(album.complete ? L.cardsAlbumDone : L.cardsAlbumProgress(album.filled, album.target))
                    .font(Theme.mono(11)).foregroundStyle(album.complete ? Theme.accent : Theme.textSecondary)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(0..<album.target, id: \.self) { i in
                        if i < album.cards.count {
                            PosterImage(path: album.cards[i].poster, title: album.cards[i].title, size: "w185").frame(width: 44)
                        } else {
                            RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.hairline, style: StrokeStyle(lineWidth: 1, dash: [3]))
                                .frame(width: PosterSize.mac(44), height: PosterSize.mac(66))
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func packView(watched: [WatchedTitle]) -> some View {
        let keys = Set(watched.map(\.key))
        let pool = Galaxy.fogCandidates(watched, profiles.profiles, watchedKeys: keys).map(\.rec)
        let week = WeeklyQuests.weekId(Date(), calendar: .current)
        let pack = Cards.pack(weekId: week, pool: pool)
        if pack.isEmpty {
            Text(L.cardsPackWaiting).font(Theme.body(14)).foregroundStyle(Theme.textSecondary)
        } else {
            let opened = pack.filter { keys.contains($0.key) }.count
            Text(L.cardsPackNote(opened, pack.count)).font(Theme.body(13)).foregroundStyle(Theme.textSecondary)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: PosterSize.mac(104)), spacing: 12)], spacing: 14) {
                ForEach(pack, id: \.key) { rec in
                    NavigationLink(value: rec.ref) {
                        VStack(alignment: .leading, spacing: 5) {
                            if keys.contains(rec.key) {
                                PosterImage(path: rec.poster, title: rec.title, size: "w342")
                                Text(L.cardsPackOpened).font(Theme.body(11)).foregroundStyle(Theme.accent)
                            } else {
                                RoundedRectangle(cornerRadius: Theme.posterRadius)
                                    .fill(LinearGradient(colors: [Theme.surfaceHigh, Theme.surface], startPoint: .top, endPoint: .bottom))
                                    .aspectRatio(2 / 3, contentMode: .fit)
                                    .overlay(Image(systemName: "questionmark").font(.system(size: Theme.s(26), weight: .bold)).foregroundStyle(Theme.accent))
                                    .overlay(RoundedRectangle(cornerRadius: Theme.posterRadius).strokeBorder(Theme.hairline, lineWidth: 1))
                                Text(L.cardsPackHintTitle).font(Theme.body(11)).foregroundStyle(Theme.textSecondary)
                            }
                            Text(rec.title).font(Theme.body(12).weight(.semibold)).foregroundStyle(Theme.text).lineLimit(1)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(keys.contains(rec.key) ? "" : L.cardsPackHintBody(rec.title))
                }
            }
        }
    }
}
