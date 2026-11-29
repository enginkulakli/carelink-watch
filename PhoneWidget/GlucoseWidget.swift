import SwiftUI
import WidgetKit

private struct PhoneGlucoseEntry: TimelineEntry {
    let date: Date
    let state: PhoneWidgetState
}

private struct PhoneGlucoseProvider: TimelineProvider {
    func placeholder(in context: Context) -> PhoneGlucoseEntry {
        PhoneGlucoseEntry(date: .now, state: .noData)
    }

    func getSnapshot(in context: Context, completion: @escaping (PhoneGlucoseEntry) -> Void) {
        let now = Date()
        let state: PhoneWidgetState = context.isPreview
            ? .reading(GlucosePayload(reading: DemoGlucose.reading(mode: .fixed, at: now)))
            : PhoneWidgetStorage.load()
        completion(PhoneGlucoseEntry(date: now, state: state))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PhoneGlucoseEntry>) -> Void) {
        let now = Date()
        let state = PhoneWidgetStorage.load()
        let dates = state.payload?.timelineDates(from: now) ?? [now]
        let entries = dates.map { PhoneGlucoseEntry(date: $0, state: state) }
        completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(30 * 60))))
    }
}

private struct PhoneGlucoseView: View {
    let entry: PhoneGlucoseEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            if let payload = entry.state.payload {
                readingView(payload)
                    .privacySensitive(!payload.isDemo)
            } else {
                Text(entry.state.status)
                    .font(.caption.bold())
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.7)
            }
        }
        .containerBackground(for: .widget) { Color(uiColor: .secondarySystemBackground) }
    }

    @ViewBuilder
    private func readingView(_ payload: GlucosePayload) -> some View {
        let reading = payload.reading
        let time = reading.measuredAt.formatted(date: .omitted, time: .shortened)
        let stale = reading.isStale(at: entry.date)
        let value = "\(reading.valueMgDl) \(reading.trend.symbol)"
        let title = payload.isDemo ? "DEMO" : "GLİKOZ"
        switch family {
        case .accessoryInline:
            if stale {
                Text(payload.isDemo ? "DEMO · ESKİ VERİ · \(time)" : "ESKİ VERİ · \(time)")
                    .accessibilityLabel("\(title), ESKİ VERİ, \(time)")
            } else {
                Text(payload.isDemo ? "DEMO \(value) · \(time)" : "\(value) · \(time)")
            }
        case .accessoryCircular:
            VStack(spacing: 0) {
                Text(payload.isDemo ? "DEMO" : "mg/dL").font(.system(size: 9))
                Text(value).font(.caption.bold())
                Text(stale ? "ESKİ VERİ" : time).font(.system(size: 8).bold())
                if stale { Text(time).font(.system(size: 8)) }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.65)
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.caption2)
                Text("\(value) mg/dL").font(.headline)
                Text(stale ? "ESKİ VERİ · \(time)" : time).font(.caption2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
        default:
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.caption.bold())
                Text(value).font(.largeTitle.bold()).monospacedDigit()
                Text("mg/dL · \(time)").font(.caption)
                if stale {
                    Text("ESKİ VERİ").font(.caption.bold())
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .lineLimit(1)
            .minimumScaleFactor(0.65)
        }
    }
}

@main
struct CareLinkPhoneGlucoseWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: PhoneWidgetStorage.kind, provider: PhoneGlucoseProvider()) { entry in
            PhoneGlucoseView(entry: entry)
        }
        .configurationDisplayName("CareLink Glikoz")
        .description("Son glikoz ölçümünü, yönünü ve ölçüm saatini gösterir.")
        .supportedFamilies([
            .accessoryInline, .accessoryCircular, .accessoryRectangular, .systemSmall, .systemMedium
        ])
    }
}
