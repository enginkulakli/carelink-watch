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

    static var appGroupAvailable: Bool { groupContainer != nil }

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
        if let url = groupContainer?.appendingPathComponent("glucose-snapshot.json"),
           let data = try? Data(contentsOf: url),
           let snapshot = try? JSONDecoder().decode(GlucoseSnapshot.self, from: data),
           snapshot.isValid() { return snapshot }
        // Read snapshots written by older versions until the first new delivery.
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
        if let directory = groupContainer {
            let url = directory.appendingPathComponent("glucose-snapshot.json")
            try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            let requestedAt = Date()
            WidgetCenter.shared.reloadTimelines(ofKind: complicationKind)
            log.notice("Watch snapshot saved; complication reload requested")
            return requestedAt
        } else {
            UserDefaults.standard.set(data, forKey: snapshotKey)
            log.notice("Watch snapshot saved locally; complication App Group unavailable")
            return nil
        }
    }

    private static var timelineDiagnosticURL: URL? {
        groupContainer?.appendingPathComponent("complication-timeline-diagnostic.json")
    }

    struct TimelineReceipt: Codable {
        let date: Date
        let snapshotSentAt: Date?
    }

    // A timestamp written by the extension. The app reads the file directly across processes.
    static func recordTimelineRequest(at date: Date, snapshot: GlucoseSnapshot?) {
        guard let url = timelineDiagnosticURL else { return }
        do {
            try JSONEncoder().encode(TimelineReceipt(date: date, snapshotSentAt: snapshot?.sentAt)).write(to: url, options: .atomic)
        } catch {
            log.error("Complication timeline diagnostic could not be written")
        }
    }

    static func lastTimelineRequest() throws -> TimelineReceipt? {
        guard let url = timelineDiagnosticURL else { return nil }
        do {
            let data = try Data(contentsOf: url)
            if let receipt = try? JSONDecoder().decode(TimelineReceipt.self, from: data) { return receipt }
            return TimelineReceipt(date: try JSONDecoder().decode(Date.self, from: data), snapshotSentAt: nil)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return nil
        }
    }
}
