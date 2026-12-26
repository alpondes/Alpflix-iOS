import SwiftUI

/// Kütüphane: duruma göre yapımlar.
struct LibraryView: View {
    @Environment(LibraryStore.self) private var store
    @State private var status: TitleStatus = .WATCHING

    var body: some View {
        let items = store.titles(with: status).map(\.ref)
        // Yeni tarz (3.34): büyük başlık, simgeli cam kısayollar, sayılı durum sekmeleri, afiş ızgarası.
        GeometryReader { geo in
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.s(22)) {
                PageHeader(title: L.tabLibrary, subtitle: L.libraryCount(store.titles.count))
                    .padding(.top, geo.safeAreaInsets.top + 12)
                shortcuts
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(TitleStatus.allCases) { s in
                            let count = store.titles(with: s).count
                            Button { status = s } label: {
                                HStack(spacing: 6) {
                                    Text(s.label).font(Theme.body(14).weight(status == s ? .semibold : .regular))
                                    Text("\(count)").font(Theme.mono(11)).foregroundStyle(status == s ? Theme.onAccent.opacity(0.8) : Theme.textSecondary)
                                }
                                .padding(.horizontal, 16)
                                .frame(minHeight: 40)
                                .background(status == s ? Theme.accent : Theme.glass, in: Capsule())
                                .overlay(Capsule().strokeBorder(status == s ? Color.clear : Color.white.opacity(0.12), lineWidth: 1))
                                .foregroundStyle(status == s ? Theme.onAccent : Theme.text)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, Theme.gutter)
                }
                if items.isEmpty {
                    MessageView(text: L.libraryEmpty)
                } else {
                    PosterGrid(items: items)
                }
            }
            .padding(.bottom, 24)
        }
        .ignoresSafeArea(edges: .top)
        }
        .navigationTitle(L.tabLibrary)
        .toolbar(.hidden, for: .navigationBar)
        .task(id: status) { await fillMissing(items) }
    }

    /// Listeler, takip, takvim, istatistik, indirilenler ve gizlenenler.
    private var shortcuts: some View {
        let items: [(String, String, LibraryRoute)] = [
            (L.lists, "list.bullet", LibraryRoute.lists),
            (L.calendar, "calendar", LibraryRoute.calendar),
            (L.stats, "chart.bar", LibraryRoute.stats),
            (L.achievementsTitle, "rosette", LibraryRoute.achievements),
            (L.tournamentTitle, "trophy", LibraryRoute.tournament),
            (L.cardsTitle, "rectangle.stack.badge.person.crop", LibraryRoute.cards),
            (L.gazetteTitle, "newspaper", LibraryRoute.gazette),
            (L.followingTitle, "person.2", LibraryRoute.following),
            (L.downloads, "arrow.down.circle", LibraryRoute.downloads),
            (L.hiddenTitle, "eye.slash", LibraryRoute.hidden),
        ]
        return LazyVGrid(columns: [GridItem(.adaptive(minimum: PosterSize.mac(200)), spacing: 10)], spacing: 10) {
            ForEach(items.indices, id: \.self) { index in
                let item = items[index]
                NavigationLink(value: item.2) { GlassTile(title: item.0, icon: item.1) }
                    .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, Theme.gutter)
    }

    /// Yedekten gelen yapımların afişi yoksa TMDB'den tamamlanır.
    private func fillMissing(_ items: [MediaRef]) async {
        for ref in items where ref.posterPath == nil {
            if let detail = try? await TMDBClient.shared.detail(ref.type, ref.tmdbId) {
                store.updateRef(detail.ref(ref.type))
            }
        }
    }
}
