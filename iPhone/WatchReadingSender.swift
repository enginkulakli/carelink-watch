import Foundation
import WatchConnectivity

/// Keeps the latest snapshot until the WatchConnectivity session is ready.
final class WatchReadingSender: NSObject, WCSessionDelegate {
    static let shared = WatchReadingSender()
    private var pendingPayload: Data?

    func start() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = self
        if session.activationState != .activated { session.activate() }
        flushIfReady()
    }

    func send(_ reading: GlucoseReading) {
        guard WCSession.isSupported() else { return }
        pendingPayload = try? JSONEncoder().encode(GlucosePayload(reading: reading))
        start()
        flushIfReady()
    }

    private func flushIfReady() {
        let session = WCSession.default
        guard session.activationState == .activated,
              session.isPaired, session.isWatchAppInstalled,
              let data = pendingPayload else { return }
        do {
            try session.updateApplicationContext(["glucosePayload": data])
            pendingPayload = nil
        } catch {
            // Retain the latest snapshot for a later attempt; never log glucose data.
        }
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        DispatchQueue.main.async { self.flushIfReady() }
    }
    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) { session.activate() }
    func sessionWatchStateDidChange(_ session: WCSession) {
        DispatchQueue.main.async { self.flushIfReady() }
    }
}
