import SwiftUI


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
