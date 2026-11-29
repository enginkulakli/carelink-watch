import Foundation
import OSLog
import WidgetKit

enum WatchSharedReading {
    static let suite = "group.com.enginkulakli.carelinkwatch"
    private static let log = Logger(subsystem: "com.enginkulakli.carelinkwatch", category: "WatchSync")
    private static let key = "lastGlucosePayload"

    private static var sharedDefaults: UserDefaults? {
        guard FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: suite) != nil else {
            return nil
        }
        return UserDefaults(suiteName: suite)
    }

    private static let snapshotKey = "glucoseSnapshot"

    static func load(forWatchApp: Bool = false) -> GlucosePayload? {
        latest(forWatchApp: forWatchApp)?.payload
    }

    static func latest(forWatchApp: Bool) -> GlucoseSnapshot? {
        let defaults = sharedDefaults ?? (forWatchApp ? .standard : nil)
        if let data = defaults?.data(forKey: snapshotKey),
           let snapshot = try? JSONDecoder().decode(GlucoseSnapshot.self, from: data),
           snapshot.isValid() { return snapshot }
        guard let data = defaults?.data(forKey: key),
              let payload = try? JSONDecoder().decode(GlucosePayload.self, from: data),
              payload.isValid() else { return nil }
        return GlucoseSnapshot(sentAt: payload.receivedAt, payload: payload)
    }

    static func save(_ snapshot: GlucoseSnapshot) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        let shared = sharedDefaults
        let defaults = shared ?? .standard
        defaults.set(data, forKey: snapshotKey)
        defaults.removeObject(forKey: key)
        let measurement = snapshot.payload?.reading.measuredAt.formatted(date: .abbreviated, time: .standard) ?? "none"
        log.notice("Watch snapshot accepted; measurement: \(measurement, privacy: .public)")
        if shared != nil {
            UserDefaults.standard.removeObject(forKey: key)
            UserDefaults.standard.removeObject(forKey: snapshotKey)
            WidgetCenter.shared.reloadTimelines(ofKind: "GlucoseComplication")
            log.notice("Watch snapshot saved; complication reload requested")
        } else {
            log.notice("Watch snapshot saved locally; complication App Group unavailable")
        }
    }
}
