import WidgetKit
import SwiftUI

struct ProtectEntry: TimelineEntry {
    let date: Date
}

struct ProtectProvider: TimelineProvider {
    func placeholder(in context: Context) -> ProtectEntry { ProtectEntry(date: .now) }
    func getSnapshot(in context: Context, completion: @escaping (ProtectEntry) -> Void) {
        completion(ProtectEntry(date: .now))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<ProtectEntry>) -> Void) {
        completion(Timeline(entries: [ProtectEntry(date: .now)], policy: .after(.now.addingTimeInterval(3600))))
    }
}

enum WG {
    static let ivory = Color(red: 0.97, green: 0.965, blue: 0.955)
    static let ink = Color(red: 0.16, green: 0.15, blue: 0.14)
    static let mute = Color(red: 0.48, green: 0.46, blue: 0.43)
    static let gold = Color(red: 0.62, green: 0.52, blue: 0.34)
}

struct ProtectWidgetView: View {
    var entry: ProtectEntry
    @Environment(\.widgetFamily) private var family
    private let open = URL(string: "safering://easy")!

    var body: some View {
        switch family {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: "hand.raised.fill")
                    .font(.system(size: 18, weight: .semibold))
            }
            .widgetURL(open)

        case .accessoryRectangular:
            HStack(spacing: 8) {
                Image(systemName: "hand.raised.fill")
                    .font(.title3.weight(.bold))
                VStack(alignment: .leading, spacing: 2) {
                    Text("HELP")
                        .font(.headline.weight(.bold))
                    Text("Big button")
                        .font(.caption2)
                        .opacity(0.85)
                }
            }
            .widgetURL(open)

        case .accessoryInline:
            Label("HELP", systemImage: "hand.raised.fill")
                .widgetURL(open)

        case .systemSmall:
            VStack(spacing: 8) {
                Image(systemName: "hand.raised.fill")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(WG.gold)
                Text("HELP")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(WG.ink)
                Text("Big button")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(WG.mute)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .containerBackground(for: .widget) { WG.ivory }
            .widgetURL(open)

        default:
            VStack(alignment: .leading, spacing: 8) {
                Text("HUMANANSWER")
                    .font(.system(size: 11, weight: .bold))
                    .tracking(1.4)
                    .foregroundStyle(WG.gold)
                Text("HELP")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(WG.ink)
                Text("Opens the big button. It does not text or call.")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(WG.mute)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .padding(14)
            .containerBackground(for: .widget) { WG.ivory }
            .widgetURL(open)
        }
    }
}

struct ProtectWidget: Widget {
    let kind = "ProtectWidget"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ProtectProvider()) { entry in
            ProtectWidgetView(entry: entry)
        }
        .configurationDisplayName("HELP")
        .description("Opens the big HELP screen. It does not text, call, or listen.")
        .supportedFamilies([
            .systemSmall,
            .systemMedium,
            .accessoryCircular,
            .accessoryRectangular,
            .accessoryInline
        ])
    }
}

@main
struct ProtectWidgetBundle: WidgetBundle {
    var body: some Widget {
        ProtectWidget()
    }
}
