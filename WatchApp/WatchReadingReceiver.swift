import Foundation
import WatchConnectivity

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

    // Required WCSessionDelegate lifecycle callbacks on platforms that expose them.
    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        guard let data = applicationContext["glucosePayload"] as? Data,
              let payload = try? JSONDecoder().decode(GlucosePayload.self, from: data) else { return }
        WatchSharedReading.save(payload)
    }
}
