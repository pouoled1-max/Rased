import WidgetKit
import SwiftUI

struct RasedEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
}

struct RasedProvider: TimelineProvider {
    func placeholder(in context: Context) -> RasedEntry {
        RasedEntry(date: Date(), snapshot: .sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (RasedEntry) -> Void) {
        completion(RasedEntry(date: Date(), snapshot: SharedFile.read() ?? (context.isPreview ? .sample : nil)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<RasedEntry>) -> Void) {
        let snapshot = SharedFile.read()
        let now = Date()
        let cal = Calendar.current
        let midnight = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: now)) ?? now.addingTimeInterval(86400)
        let entries = [RasedEntry(date: now, snapshot: snapshot),
                       RasedEntry(date: midnight.addingTimeInterval(60), snapshot: snapshot)]
        completion(Timeline(entries: entries, policy: .after(midnight.addingTimeInterval(3600))))
    }
}

struct RasedTodayWidget: Widget {
    let kind = "RasedToday"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: RasedProvider()) { entry in
            WidgetRoot(entry: entry)
        }
        .configurationDisplayName("راصد · ميزانية اليوم")
        .description("كم باقي لك تصرف اليوم، وباقي الدورة، وأقرب التزام.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct WidgetRoot: View {
    @Environment(\.widgetFamily) private var family
    let entry: RasedEntry

    var body: some View {
        RasedWidgetView(snapshot: entry.snapshot, date: entry.date, family: family)
            .containerBackground(for: .widget) {
                if family == .systemSmall || family == .systemMedium {
                    WidgetHeroBackground()
                } else {
                    Color.clear
                }
            }
            .widgetURL(URL(string: "rased://home"))
    }
}

@main
struct RasedWidgetBundle: WidgetBundle {
    var body: some Widget {
        RasedTodayWidget()
    }
}
