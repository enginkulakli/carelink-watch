import SwiftUI
import WidgetKit

struct GlucoseEntry: TimelineEntry {
    let date: Date
    let reading: GlucoseReading
}

struct GlucoseProvider: TimelineProvider {
    func placeholder(in context: Context) -> GlucoseEntry {
        GlucoseEntry(date: .now, reading: DemoGlucose.reading)
    }

    func getSnapshot(in context: Context, completion: @escaping (GlucoseEntry) -> Void) {
        completion(placeholder(in: context))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<GlucoseEntry>) -> Void) {
        let entry = placeholder(in: context)
        completion(Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(15 * 60))))
    }
}

struct GlucoseComplicationView: View {
    let entry: GlucoseEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        let reading = entry.reading
        Group {
            switch family {
            case .accessoryCircular:
                VStack(spacing: 1) {
                    Text(reading.isStale ? "ESKİ" : "\(reading.valueMgDl)")
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .minimumScaleFactor(0.6)
                    Text(reading.trend.symbol).font(.caption2)
                }
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 2) {
                    Text("GLİKOZ").font(.caption2)
                    Text(reading.isStale ? "Veri eski" : "\(reading.valueMgDl) mg/dL \(reading.trend.symbol)")
                        .font(.headline)
                        .minimumScaleFactor(0.7)
                    Text(reading.measuredAt, style: .time).font(.caption2)
                }
            case .accessoryInline:
                Text(reading.isStale ? "Glikoz: veri eski" : "Glikoz \(reading.valueMgDl) \(reading.trend.symbol)")
            default:
                Text("\(reading.valueMgDl) \(reading.trend.symbol)")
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
    var body: some Widget {
        GlucoseComplication()
    }
}
