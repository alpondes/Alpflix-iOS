import SwiftUI
import WidgetKit

/// Alpflix widget'ları (Aşama 8.1): ana ekran (küçük, orta) ve kilit ekranı (dikdörtgen, satır, yuvarlak).
@main
struct AlpflixWidgets: WidgetBundle {
    var body: some Widget {
        TonightWidget()
        UpNextWidget()
        CountdownWidget()
        DownloadLiveActivity()
    }
}

struct TonightWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AlpflixTonight", provider: SnapshotProvider()) { entry in
            TonightView(entry: entry).widgetBackground()
        }
        .configurationDisplayName(WL.tonight)
        .description(WL.tonightDesc)
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}

struct UpNextWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AlpflixUpNext", provider: SnapshotProvider()) { entry in
            UpNextView(entry: entry).widgetBackground()
        }
        .configurationDisplayName(WL.upNext)
        .description(WL.upNextDesc)
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}

struct CountdownWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AlpflixCountdown", provider: SnapshotProvider()) { entry in
            CountdownView(entry: entry).widgetBackground()
        }
        .configurationDisplayName(WL.countdown)
        .description(WL.countdownDesc)
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline, .accessoryCircular])
    }
}

extension View {
    /// Uygulamanın zemini; kilit ekranında sistem arka planı.
    func widgetBackground() -> some View {
        containerBackground(for: .widget) { Theme.background }
    }
}
