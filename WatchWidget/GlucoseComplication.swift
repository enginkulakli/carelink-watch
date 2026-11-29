import OSLog
import SwiftUI
import WidgetKit

struct GlucoseEntry: TimelineEntry {
    let date: Date
    let payload: GlucosePayload?
}

struct GlucoseProvider: TimelineProvider {
    private static let log = Logger(subsystem: "com.enginkulakli.carelinkwatch", category: "Complication")

    func placeholder(in context: Context) -> GlucoseEntry {
        GlucoseEntry(date: .now, payload: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (GlucoseEntry) -> Void) {
        completion(GlucoseEntry(date: .now, payload: WatchSharedReading.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<GlucoseEntry>) -> Void) {
        let now = Date()
        let snapshot = WatchSharedReading.latest(forWatchApp: false)
        if !context.isPreview {
            WatchSharedReading.recordTimelineRequest(at: now, snapshot: snapshot)
        }
        let payload = snapshot?.payload
        let measurement = payload?.reading.measuredAt.formatted(date: .abbreviated, time: .standard) ?? "none"
        Self.log.notice("Timeline requested; measurement read: \(measurement, privacy: .public)")
        let entries = (payload?.timelineDates(from: now) ?? [now]).map {
            GlucoseEntry(date: $0, payload: payload)
        }
        completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(15 * 60))))
    }
}

struct GlucoseComplicationView: View {
    let entry: GlucoseEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            if let payload = entry.payload {
                readingView(payload)
            } else {
                Text("Veri yok")
            }
        }
        .containerBackground(for: .widget) { Color.clear }
    }

    @ViewBuilder
    private func readingView(_ payload: GlucosePayload) -> some View {
        let reading = payload.reading
        let stale = reading.isStale(at: entry.date)
        let value = "\(reading.valueMgDl) \(reading.trend.symbol)"
        let time = reading.measuredAt.formatted(date: .omitted, time: .shortened)
        switch family {
        case .accessoryCircular:
            VStack(spacing: 0) {
                Text(payload.isDemo ? "DEMO" : "mg/dL").font(.system(size: 8))
                Text(value).font(.caption.bold())
                Text(stale ? "ESKİ VERİ" : time).font(.system(size: 8))
            }
            .minimumScaleFactor(0.65)
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                Text(payload.isDemo ? "DEMO" : "GLİKOZ").font(.caption2)
                Text("\(value) mg/dL").font(.headline)
                Text(stale ? "ESKİ VERİ · \(time)" : time).font(.caption2)
            }
            .minimumScaleFactor(0.7)
        default:
            if stale {
                Text(payload.isDemo ? "DEMO · ESKİ VERİ" : "ESKİ VERİ")
            } else {
                Text(payload.isDemo ? "DEMO \(value) · \(time)" : "\(value) · \(time)")
            }
        }
    }
}

struct GlucoseComplication: Widget {
    let kind = WatchSharedReading.complicationKind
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
