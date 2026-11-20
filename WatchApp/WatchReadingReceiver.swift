import Foundation
import WatchConnectivity
import WidgetKit

/// App Group must match the watch app and widget entitlements in Xcode.
enum WatchSharedReading {
    static let suite = "group.com.carelinkwatch.shared"
    static let key = "lastGlucosePayload"

    static func load() -> GlucosePayload? {
        guard let data = UserDefaults(suiteName: suite)?.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(GlucosePayload.self, from: data)
    }

    static func save(_ payload: GlucosePayload) {
        guard payload.version == 1 else { return }
        guard (40...400).contains(payload.reading.valueMgDl) else { return }
        guard payload.reading.measuredAt <= Date().addingTimeInterval(60) else { return }
        UserDefaults(suiteName: suite)?.set(try? JSONEncoder().encode(payload), forKey: key)
        WidgetCenter.shared.reloadTimelines(ofKind: "GlucoseComplication")
    }
}

final class WatchReadingReceiver: NSObject, WCSessionDelegate {
    static let shared = WatchReadingReceiver()

    func start() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        if let data = session.receivedApplicationContext["glucosePayload"] as? Data,
           let payload = try? JSONDecoder().decode(GlucosePayload.self, from: data) {
            WatchSharedReading.save(payload)
        }
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        guard let data = applicationContext["glucosePayload"] as? Data,
              let payload = try? JSONDecoder().decode(GlucosePayload.self, from: data) else { return }
        WatchSharedReading.save(payload)
    }
}
