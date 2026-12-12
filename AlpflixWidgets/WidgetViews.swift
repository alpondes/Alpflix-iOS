import SwiftUI
import WidgetKit

// MARK: Ortak parçalar

/// Küçük afiş; görsel yoksa adın baş harfi.
struct WidgetPoster: View {
    let image: UIImage?
    let title: String
    var width: CGFloat = 44

    var body: some View {
        ZStack {
            Theme.surfaceHigh
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Text(String(title.prefix(1)).uppercaseTr).font(Theme.title(width * 0.4)).foregroundStyle(Theme.textSecondary)
            }
        }
        .frame(width: width, height: width * 1.5)
        .clipShape(RoundedRectangle(cornerRadius: width * 0.18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: width * 0.18, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
    }
}

/// Üst etiket: mono, büyük harf, ikincil renk.
struct WidgetKicker: View {
    let text: String
    var body: some View {
        Text(text.uppercaseTr).font(Theme.mono(10)).tracking(0.6).foregroundStyle(Theme.textSecondary).lineLimit(1)
    }
}

/// Satır: afiş, ad, ikinci satır.
struct WidgetRow: View {
    let entry: SnapshotEntry
    let item: WidgetSnapshot.Item
    let secondary: String
    var progress: Double?

    var body: some View {
        HStack(spacing: 10) {
            WidgetPoster(image: entry.poster(item), title: item.title, width: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title).font(Theme.body(13).weight(.semibold)).foregroundStyle(Theme.text).lineLimit(1)
                Text(secondary).font(Theme.mono(11)).foregroundStyle(Theme.textSecondary).lineLimit(1)
                if let progress { ProgressBar(value: progress).padding(.top, 2) }
            }
            Spacer(minLength: 0)
        }
    }
}

struct ProgressBar: View {
    let value: Double
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.border)
                Capsule().fill(Theme.accent).frame(width: geo.size.width * max(0, min(1, value)))
            }
        }
        .frame(height: 3)
    }
}

/// Boş durum (özet yok ya da liste boş).
struct WidgetEmpty: View {
    let title: String
    let message: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            WidgetKicker(text: title)
            Spacer(minLength: 0)
            Text(message).font(Theme.body(13)).foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

private extension WidgetSnapshot.Item {
    /// "S01B05 · bölüm adı" ya da yalnız biri.
    var episodeLine: String {
        [code, detail].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

// MARK: Bu akşam

struct TonightView: View {
    let entry: SnapshotEntry
    @Environment(\.widgetFamily) private var family

    private var items: [WidgetSnapshot.Item] { entry.snapshot.tonight(on: entry.date, calendar: .current) }

    var body: some View {
        switch family {
        case .accessoryInline:
            Text(items.isEmpty ? WL.tonightNone : "\(WL.tonight): \(items.map(\.title).joined(separator: ", "))")
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                Text(WL.tonight).font(.headline).widgetAccentable()
                if items.isEmpty {
                    Text(WL.tonightNone).font(.caption)
                } else {
                    ForEach(items.prefix(2)) { Text("\($0.title) \($0.code ?? "")").font(.caption).lineLimit(1) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        default:
            if !entry.hasData {
                WidgetEmpty(title: WL.tonight, message: WL.openApp)
            } else if family == .systemMedium && !items.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        WidgetKicker(text: WL.tonight)
                        Spacer()
                        Text(WL.episodes(items.count)).font(Theme.mono(11)).foregroundStyle(Theme.accent)
                    }
                    ForEach(items.prefix(3)) { item in
                        Link(destination: item.url ?? URL(string: "alpflix://")!) {
                            WidgetRow(entry: entry, item: item, secondary: item.episodeLine)
                        }
                    }
                    Spacer(minLength: 0)
                }
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    WidgetKicker(text: WL.tonight)
                    Spacer(minLength: 0)
                    Text("\(items.count)")
                        .font(Theme.display(44)).tracking(-1)
                        .foregroundStyle(items.isEmpty ? Theme.textSecondary : Theme.accent)
                    Text(items.isEmpty ? WL.tonightNone : items.map(\.title).joined(separator: ", "))
                        .font(Theme.body(12)).foregroundStyle(Theme.text).lineLimit(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .widgetURL(items.first?.url)
            }
        }
    }
}

// MARK: Sıradaki bölüm

struct UpNextView: View {
    let entry: SnapshotEntry
    @Environment(\.widgetFamily) private var family

    private var items: [WidgetSnapshot.Item] { entry.snapshot.upNext }

    var body: some View {
        switch family {
        case .accessoryInline:
            Text(items.first.map { "\($0.title) \($0.code ?? "")" } ?? WL.upNextNone)
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                Text(WL.upNext).font(.headline).widgetAccentable()
                if let first = items.first {
                    Text(first.title).font(.caption).lineLimit(1)
                    Text(first.detail ?? first.code ?? "").font(.caption2).lineLimit(1)
                } else {
                    Text(WL.upNextNone).font(.caption)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .widgetURL(items.first?.url)
        default:
            if !entry.hasData {
                WidgetEmpty(title: WL.upNext, message: WL.openApp)
            } else if items.isEmpty {
                WidgetEmpty(title: WL.upNext, message: WL.upNextNone)
            } else if family == .systemMedium {
                VStack(alignment: .leading, spacing: 8) {
                    WidgetKicker(text: WL.upNext)
                    ForEach(items.prefix(3)) { item in
                        Link(destination: item.url ?? URL(string: "alpflix://")!) {
                            WidgetRow(entry: entry, item: item, secondary: item.detail ?? item.code ?? "", progress: item.progress)
                        }
                    }
                    Spacer(minLength: 0)
                }
            } else if let first = items.first {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .top) {
                        WidgetPoster(image: entry.poster(first), title: first.title, width: 40)
                        Spacer(minLength: 4)
                        WidgetKicker(text: WL.upNext)
                    }
                    Spacer(minLength: 0)
                    Text(first.title).font(Theme.body(14).weight(.semibold)).foregroundStyle(Theme.text).lineLimit(2)
                    Text(first.detail ?? first.code ?? "").font(Theme.mono(11)).foregroundStyle(Theme.textSecondary).lineLimit(1)
                    if let progress = first.progress { ProgressBar(value: progress) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .widgetURL(first.url)
            }
        }
    }
}

// MARK: Geri sayım

struct CountdownView: View {
    let entry: SnapshotEntry
    @Environment(\.widgetFamily) private var family

    private var items: [WidgetSnapshot.Item] { entry.snapshot.upcoming(after: entry.date, calendar: .current) }

    private func days(_ item: WidgetSnapshot.Item) -> Int {
        item.date.map { WidgetSnapshot.daysUntil($0, from: entry.date, calendar: .current) } ?? 0
    }

    var body: some View {
        switch family {
        case .accessoryInline:
            Text(items.first.map { "\($0.title): \(WL.when(days($0)))" } ?? WL.countdownNone)
        case .accessoryCircular:
            if let first = items.first {
                VStack(spacing: 0) {
                    Text("\(days(first))").font(.title2.weight(.bold)).widgetAccentable()
                    Text(WL.dayUnit).font(.caption2)
                }
                .widgetURL(first.url)
            } else {
                Image(systemName: "calendar")
            }
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                Text(WL.countdown).font(.headline).widgetAccentable()
                if let first = items.first {
                    Text(first.title).font(.caption).lineLimit(1)
                    Text("\(first.code ?? "") · \(WL.when(days(first)))").font(.caption2).lineLimit(1)
                } else {
                    Text(WL.countdownNone).font(.caption)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .widgetURL(items.first?.url)
        default:
            if !entry.hasData {
                WidgetEmpty(title: WL.countdown, message: WL.openApp)
            } else if items.isEmpty {
                WidgetEmpty(title: WL.countdown, message: WL.countdownNone)
            } else if family == .systemMedium {
                VStack(alignment: .leading, spacing: 8) {
                    WidgetKicker(text: WL.countdown)
                    ForEach(items.prefix(3)) { item in
                        Link(destination: item.url ?? URL(string: "alpflix://")!) {
                            HStack {
                                WidgetRow(entry: entry, item: item, secondary: item.episodeLine)
                                Text(WL.when(days(item))).font(Theme.mono(12)).foregroundStyle(days(item) <= 1 ? Theme.accent : Theme.text)
                            }
                        }
                    }
                    Spacer(minLength: 0)
                }
            } else if let first = items.first {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .top) {
                        WidgetKicker(text: WL.countdown)
                        Spacer(minLength: 4)
                        WidgetPoster(image: entry.poster(first), title: first.title, width: 30)
                    }
                    Spacer(minLength: 0)
                    let d = days(first)
                    Text(d <= 1 ? WL.when(d) : WL.days(d))
                        .font(Theme.display(d <= 1 ? 28 : 34)).tracking(-1).foregroundStyle(Theme.accent).lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text(first.title).font(Theme.body(13).weight(.semibold)).foregroundStyle(Theme.text).lineLimit(1)
                    Text(first.code ?? "").font(Theme.mono(11)).foregroundStyle(Theme.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .widgetURL(first.url)
            }
        }
    }
}
