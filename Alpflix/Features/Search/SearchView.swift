import SwiftUI

@MainActor
@Observable
final class SearchModel {
    var query = ""
    var results: [MediaRef] = []
    /// Kişiler (oyuncu, yönetmen; 3.35).
    var people: [TMDBPersonHit] = []
    var searching = false
    var error: String?

    func search() async {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.count >= 2 else {
            results = []
            people = []
            return
        }
        // Yazarken her harfte değil, kısa bir duraksamadan sonra.
        try? await Task.sleep(nanoseconds: 350_000_000)
        if Task.isCancelled || text != query.trimmingCharacters(in: .whitespacesAndNewlines) { return }
        searching = true
        defer { searching = false }
        do {
            async let titles = TMDBClient.shared.search(text)
            async let persons = try? TMDBClient.shared.searchPeople(text)
            results = try await titles
            people = Array((await persons ?? []).prefix(20))
            error = nil
        } catch {
            if !Task.isCancelled { self.error = errorText(error) }
        }
    }
}

struct SearchView: View {
    @State private var model = SearchModel()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if model.query.trimmingCharacters(in: .whitespaces).count < 2 {
                    // Yeni tarz (3.34): sade boş durum.
                    VStack(spacing: 14) {
                        IconBadge(icon: "magnifyingglass", size: 56)
                        Text(L.searchHint).font(Theme.body(15)).foregroundStyle(Theme.textSecondary).multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, Theme.s(80))
                    .padding(.horizontal, Theme.gutter)
                } else if let error = model.error {
                    MessageView(text: error)
                } else if model.results.isEmpty && model.people.isEmpty && !model.searching {
                    MessageView(text: L.searchEmpty)
                }
                if !model.people.isEmpty && model.query.trimmingCharacters(in: .whitespaces).count >= 2 {
                    peopleRow
                }
                // Gruplu sonuç (8.9): diziler ve filmler ayrı.
                ForEach(SearchGroups.make(model.results)) { group in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(group.type == .tv ? L.searchSeries : L.searchMovies)
                                .font(Theme.title(22)).tracking(-0.2).foregroundStyle(Theme.text)
                            Text("\(group.items.count)").font(Theme.mono(12)).foregroundStyle(Theme.textSecondary)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, Theme.gutter)
                        PosterGrid(items: group.items)
                    }
                }
            }
            .padding(.vertical, 12)
        }
        .navigationTitle(L.tabSearch)
        .navigationBarTitleDisplayMode(.large)
        .searchable(text: $model.query, placement: .navigationBarDrawer(displayMode: .always), prompt: L.searchPrompt)
        .modifier(SearchFocusOnRequest())
        .autocorrectionDisabled()
        .task(id: model.query) { await model.search() }
    }

    /// Kişiler: yuvarlak fotoğraf, ad ve alan; dokununca kişi sayfası.
    private var peopleRow: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(L.searchPeople).font(Theme.title(22)).tracking(-0.2).foregroundStyle(Theme.text)
                Text("\(model.people.count)").font(Theme.mono(12)).foregroundStyle(Theme.textSecondary)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Theme.gutter)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: Theme.s(14)) {
                    ForEach(model.people) { person in
                        NavigationLink(value: PersonRoute(id: person.id)) {
                            VStack(spacing: 6) {
                                RemoteImage(url: TMDBImage.profile(person.profilePath)) { image in
                                    image.resizable().aspectRatio(contentMode: .fill)
                                } placeholder: {
                                    Image(systemName: "person.fill").font(.system(size: Theme.s(28))).foregroundStyle(Theme.textSecondary)
                                        .frame(maxWidth: .infinity, maxHeight: .infinity).background(Theme.glassHigh)
                                }
                                .frame(width: PosterSize.mac(84), height: PosterSize.mac(84))
                                .clipShape(Circle())
                                .overlay(Circle().strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
                                Text(person.name).font(Theme.body(13).weight(.semibold)).foregroundStyle(Theme.text)
                                    .lineLimit(2, reservesSpace: true).multilineTextAlignment(.center)
                                if let dept = person.knownForDepartment {
                                    Text(dept == "Acting" ? L.departmentActing : (dept == "Directing" ? L.departmentDirecting : dept))
                                        .font(Theme.body(11)).foregroundStyle(Theme.textSecondary).lineLimit(1)
                                }
                            }
                            .frame(width: PosterSize.mac(96))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, Theme.gutter)
            }
        }
    }

}

/// ⌘F (Mac menüsü): arama alanını odaklar (iOS 18+; öncesinde yalnız sekme açılır).
private struct SearchFocusOnRequest: ViewModifier {
    var nav = AppNavigation.shared
    @FocusState private var focused: Bool

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content
                .searchFocused($focused)
                .onChange(of: nav.searchRequest) { _, _ in focused = true }
        } else {
            content
        }
    }

}
