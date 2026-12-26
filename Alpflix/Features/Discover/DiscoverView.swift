import SwiftUI

@MainActor
@Observable
final class DiscoverModel {
    var type: MediaType = .movie
    var genres: [TMDBGenre] = []
    var genre: Int?
    var items: [MediaRef] = []
    var error: String?
    private var page = 0
    private var totalPages = 1
    private var loading = false

    func reload() async {
        page = 0
        totalPages = 1
        items = []
        genres = (try? await TMDBClient.shared.genres(type)) ?? genres
        await more()
    }

    func more() async {
        guard !loading, page < totalPages else { return }
        loading = true
        defer { loading = false }
        do {
            let result = try await TMDBClient.shared.discover(type, genre: genre, page: page + 1)
            page += 1
            totalPages = result.totalPages ?? 1
            let new = await TMDBClient.shared.names(result.results, fallback: type)
            items += new.filter { n in !items.contains { $0.id == n.id } }
            error = nil
        } catch {
            self.error = errorText(error)
        }
    }
}

/// Keşfet: film/dizi, türe göre popüler yapımlar (sonsuz kaydırma).
struct DiscoverView: View {
    @State private var model = DiscoverModel()
    @Environment(LibraryStore.self) private var store

    var body: some View {
        // Yeni tarz (3.34): büyük başlık, cam film/dizi seçici, tür hapları, araçlar, ızgara.
        GeometryReader { geo in
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.s(18)) {
                PageHeader(title: L.tabDiscover) {
                    NavigationLink(value: PlatformsRoute()) {
                        Label(L.platforms, systemImage: "tv")
                            .font(Theme.body(14).weight(.medium))
                            .padding(.horizontal, 16)
                            .frame(minHeight: 44)
                            .glassCapsule()
                            .foregroundStyle(Theme.text)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, geo.safeAreaInsets.top + 12)
                HStack(spacing: 4) {
                    typeTab(L.movies, .movie)
                    typeTab(L.series, .tv)
                }
                .padding(4)
                .background(Theme.glass, in: Capsule())
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
                .padding(.horizontal, Theme.gutter)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        chip(L.all, selected: model.genre == nil) { model.genre = nil }
                        ForEach(model.genres) { g in
                            chip(g.name, selected: model.genre == g.id) { model.genre = g.id }
                        }
                    }
                    .padding(.horizontal, Theme.gutter)
                }
                // Keşif araçları (3.6; Android'deki "Keşif araçları" menüsü).
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        tool(L.shortsTitle, "play.rectangle.on.rectangle", .shorts)
                    }
                    .padding(.horizontal, Theme.gutter)
                }
                .accessibilityLabel(L.discoverTools)
                if let error = model.error, model.items.isEmpty {
                    MessageView(text: error) { Task { await model.reload() } }
                }
                PosterGrid(items: store.visible(model.items), trailerPreviews: true) { Task { await model.more() } }
            }
            .padding(.bottom, 24)
        }
        .ignoresSafeArea(edges: .top)
        }
        .navigationTitle(L.tabDiscover)
        .toolbar(.hidden, for: .navigationBar)
        .task { if model.items.isEmpty { await model.reload() } }
        .onChange(of: model.type) { _, _ in
            model.genre = nil
            Task { await model.reload() }
        }
        .onChange(of: model.genre) { _, _ in Task { await model.reload() } }
    }

    private func typeTab(_ title: String, _ type: MediaType) -> some View {
        Button { model.type = type } label: {
            Text(title)
                .font(Theme.body(15).weight(model.type == type ? .semibold : .regular))
                .frame(maxWidth: .infinity, minHeight: 40)
                .background(model.type == type ? Theme.glassHigh : Color.clear, in: Capsule())
                .foregroundStyle(model.type == type ? Theme.text : Theme.textSecondary)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func tool(_ title: String, _ icon: String, _ value: DiscoverTool) -> some View {
        NavigationLink(value: value) {
            Label(title, systemImage: icon)
                .font(Theme.body(14))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Theme.glass, in: Capsule())
                .overlay(Capsule().strokeBorder(Theme.hairline, lineWidth: 1))
                .foregroundStyle(Theme.text)
        }
        .buttonStyle(.plain)
    }

    private func chip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(Theme.body(14))
                .padding(.horizontal, 14)
                .frame(minHeight: 40)
                .background(selected ? Theme.accent : Theme.glassHigh, in: Capsule())
                .foregroundStyle(selected ? Theme.onAccent : Theme.text)
        }
        .buttonStyle(.plain)
    }
}
