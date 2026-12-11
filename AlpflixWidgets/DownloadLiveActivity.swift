import ActivityKit
import SwiftUI
import WidgetKit

/// İndirmelerin Canlı Etkinliği (Aşama 9.1): kilit ekranı ve Dynamic Island.
struct DownloadLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: DownloadActivityAttributes.self) { context in
            DownloadLockView(state: context.state)
                .padding(16)
                .activityBackgroundTint(Theme.background)
                .activitySystemActionForegroundColor(Theme.accent)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: context.state.finished ? "checkmark.circle.fill" : "arrow.down.circle.fill")
                        .font(.title2)
                        .foregroundStyle(Theme.accent)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(WL.downloadCount(context.state.done, context.state.total)).font(Theme.mono(13)).foregroundStyle(Theme.text)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(WL.downloadLine(context.state)).font(Theme.body(14).weight(.semibold)).lineLimit(1)
                        ProgressView(value: context.state.fraction).tint(Theme.accent)
                    }
                }
            } compactLeading: {
                Image(systemName: "arrow.down.circle.fill").foregroundStyle(Theme.accent)
            } compactTrailing: {
                Text("\(Int((context.state.fraction * 100).rounded()))%").font(Theme.mono(12)).foregroundStyle(Theme.text)
            } minimal: {
                ProgressView(value: context.state.fraction)
                    .progressViewStyle(.circular)
                    .tint(Theme.accent)
            }
        }
    }
}

struct DownloadLockView: View {
    let state: DownloadActivityAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(WL.downloads.uppercaseTr).font(Theme.mono(11)).tracking(0.6).foregroundStyle(Theme.textSecondary)
                Spacer()
                Text(WL.downloadCount(state.done, state.total)).font(Theme.mono(12)).foregroundStyle(Theme.accent)
            }
            Text(WL.downloadLine(state)).font(Theme.body(15).weight(.semibold)).foregroundStyle(Theme.text).lineLimit(1)
            ProgressView(value: state.fraction).tint(Theme.accent)
        }
    }
}
