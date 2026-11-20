import Foundation
import WatchConnectivity

/// Sends a compact snapshot. Delivery to the watch is managed by watchOS.
final class WatchReadingSender: NSObject, WCSessionDelegate {
    static let shared = WatchReadingSender()

    func start() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func send(_ reading: GlucoseReading) {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated, session.isPaired,
              session.isWatchAppInstalled else { return }
        do {
            let data = try JSONEncoder().encode(GlucosePayload(reading: reading))
            try session.updateApplicationContext(["glucosePayload": data])
        } catch {
            // Never log sensitive reading data.
        }
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {}
    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) { session.activate() }
}
