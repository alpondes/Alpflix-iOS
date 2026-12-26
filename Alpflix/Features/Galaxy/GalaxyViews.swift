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

/// Sinema kartları (Android ile aynı): koleksiyon, albümler ve haftanın paketi.
struct CardsView: View {
    @Environment(LibraryStore.self) private var store
    var profiles = TitleProfiles.shared
    var genres = GenreNames.shared
    @State private var tab = 0

    var body: some View {
        let watched = TitleProfiles.watched(store).titles
        let cards = Cards.collection(watched, profiles.profiles)
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                PageHeader(title: L.cardsTitle, subtitle: cards.isEmpty ? nil : L.cardsCount(cards.count))
                    .padding(.horizontal, -Theme.gutter)
                GlassSegmented(options: [(L.cardsTabCollection, 0), (L.cardsTabAlbums, 1), (L.cardsTabPack, 2)], selection: $tab)
                    .frame(maxWidth: 520)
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
        .glassPage(L.cardsTitle)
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
