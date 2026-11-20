import Foundation
import WidgetKit

/// Shared by watch app and its WidgetKit extension.
/// Requires a matching App Group entitlement on both targets.
enum WatchSharedReading {
    static let suite = "group.com.enginkulakli.carelinkwatch"
    static let key = "lastGlucosePayload"

    static func load() -> GlucosePayload? {
        guard let data = UserDefaults(suiteName: suite)?.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(GlucosePayload.self, from: data)
    }

    static func save(_ payload: GlucosePayload) {
        guard payload.version == 1,
              (40...400).contains(payload.reading.valueMgDl),
              payload.reading.measuredAt <= Date().addingTimeInterval(60),
              let data = try? JSONEncoder().encode(payload) else { return }
        UserDefaults(suiteName: suite)?.set(data, forKey: key)
        WidgetCenter.shared.reloadTimelines(ofKind: "GlucoseComplication")
    }
}
