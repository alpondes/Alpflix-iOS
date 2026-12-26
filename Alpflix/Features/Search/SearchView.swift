import SwiftUI

@MainActor
@Observable
final class SearchModel {
    var query = ""
    var results: [MediaRef] = []
    var searching = false
    var error: String?

    func search() async {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.count >= 2 else {
            results = []
            return
        }
        // Yazarken her harfte değil, kısa bir duraksamadan sonra.
        try? await Task.sleep(nanoseconds: 350_000_000)
        if Task.isCancelled || text != query.trimmingCharacters(in: .whitespacesAndNewlines) { return }
        searching = true
        defer { searching = false }
        do {
            results = try await TMDBClient.shared.search(text)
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
                } else if model.results.isEmpty && !model.searching {
                    MessageView(text: L.searchEmpty)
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
