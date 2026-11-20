import SwiftUI
import WidgetKit

struct GlucoseEntry: TimelineEntry {
    let date: Date
    let payload: GlucosePayload?
}

struct GlucoseProvider: TimelineProvider {
    func placeholder(in context: Context) -> GlucoseEntry {
        GlucoseEntry(date: .now, payload: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (GlucoseEntry) -> Void) {
        completion(GlucoseEntry(date: .now, payload: WatchSharedReading.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<GlucoseEntry>) -> Void) {
        let entry = GlucoseEntry(date: .now, payload: WatchSharedReading.load())
        completion(Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(15 * 60))))
    }
}

struct GlucoseComplicationView: View {
    let entry: GlucoseEntry
    @Environment(\.widgetFamily) private var family

    private var label: String {
        guard let payload = entry.payload else { return "Veri yok" }
        if payload.isDemo { return "DEMO" }
        if payload.reading.isStale { return "ESKİ" }
        return "\(payload.reading.valueMgDl)"
    }

    var body: some View {
        Group {
            switch family {
            case .accessoryCircular:
                VStack(spacing: 1) {
                    Text(label).font(.system(size: 17, weight: .bold, design: .rounded))
                    Text(entry.payload?.isDemo == true ? "TEST" : (entry.payload?.reading.trend.symbol ?? "?"))
                        .font(.caption2)
                }
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.payload?.isDemo == true ? "DEMO • TEST" : "GLİKOZ").font(.caption2)
                    Text(entry.payload?.isDemo == true ? "Gerçek ölçüm değil" : (entry.payload.map { "\($0.reading.valueMgDl) mg/dL \($0.reading.trend.symbol)" } ?? "Veri yok"))
                        .font(.headline).minimumScaleFactor(0.7)
                    if let reading = entry.payload?.reading {
                        Text(reading.measuredAt, style: .time).font(.caption2)
                    }
                }
            case .accessoryInline:
                Text(entry.payload?.isDemo == true ? "DEMO: test verisi" : (entry.payload.map { "Glikoz \($0.reading.valueMgDl) \($0.reading.trend.symbol)" } ?? "Glikoz: veri yok"))
            default:
                Text(label)
            }
        }
        .containerBackground(for: .widget) { Color.clear }
    }
}

struct GlucoseComplication: Widget {
    let kind = "GlucoseComplication"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: GlucoseProvider()) { entry in
            GlucoseComplicationView(entry: entry)
        }
        .configurationDisplayName("CareLink Glikoz")
        .description("Saat kadranında glikoz değerini gösterir.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

@main
struct CareLinkWatchWidgetBundle: WidgetBundle {
    var body: some Widget { GlucoseComplication() }
}
