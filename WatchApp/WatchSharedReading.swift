import Foundation
import OSLog
import WidgetKit

enum WatchSharedReading {
    static let suite = "group.com.enginkulakli.carelinkwatch"
    private static let log = Logger(subsystem: "com.enginkulakli.carelinkwatch", category: "WatchSync")
    static let complicationKind = "GlucoseComplication"
    private static let key = "lastGlucosePayload"

    private static var groupContainer: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: suite)
    }

    static var appGroupAvailable: Bool { sharedDefaults != nil }

    private static var sharedDefaults: UserDefaults? {
        guard groupContainer != nil else {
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

    static func save(_ snapshot: GlucoseSnapshot) throws -> Date? {
        let data = try JSONEncoder().encode(snapshot)
        let shared = sharedDefaults
        let defaults = shared ?? .standard
        defaults.set(data, forKey: snapshotKey)
        defaults.removeObject(forKey: key)
        let measurement = snapshot.payload?.reading.measuredAt.formatted(date: .abbreviated, time: .standard) ?? "none"
        log.notice("Watch snapshot accepted; measurement: \(measurement, privacy: .public)")
        if shared != nil {
            UserDefaults.standard.removeObject(forKey: key)
            UserDefaults.standard.removeObject(forKey: snapshotKey)
            let requestedAt = Date()
            WidgetCenter.shared.reloadTimelines(ofKind: complicationKind)
            log.notice("Watch snapshot saved; complication reload requested")
            return requestedAt
        } else {
            log.notice("Watch snapshot saved locally; complication App Group unavailable")
            return nil
        }
    }

    private static var timelineDiagnosticURL: URL? {
        groupContainer?.appendingPathComponent("complication-timeline-diagnostic.json")
    }

    // A timestamp written by the extension. The app reads the file directly across processes.
    static func recordTimelineRequest(at date: Date) {
        guard let url = timelineDiagnosticURL else { return }
        do {
            try JSONEncoder().encode(date).write(to: url, options: .atomic)
        } catch {
            log.error("Complication timeline diagnostic could not be written")
        }
    }

    static func lastTimelineRequest() throws -> Date? {
        guard let url = timelineDiagnosticURL else { return nil }
        do {
            return try JSONDecoder().decode(Date.self, from: Data(contentsOf: url))
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return nil
        }
    }
}
