import Foundation
import Combine
import WatchConnectivity

final class WatchReadingReceiver: NSObject, ObservableObject, WCSessionDelegate {
    static let shared = WatchReadingReceiver()
    @Published private(set) var payload: GlucosePayload? = WatchSharedReading.load(forWatchApp: true)

    private var snapshot = WatchSharedReading.latest(forWatchApp: true)

    func start() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = self
        if session.activationState != .activated { session.activate() }
    }

    private func receive(_ context: [String: Any]) {
        let decoder = JSONDecoder()
        let incoming: GlucoseSnapshot
        if let data = context["glucoseSnapshot"] as? Data,
           let updated = try? decoder.decode(GlucoseSnapshot.self, from: data) {
            incoming = updated
        } else if let data = context["glucosePayload"] as? Data,
                  let payload = try? decoder.decode(GlucosePayload.self, from: data) {
            incoming = GlucoseSnapshot(sentAt: payload.receivedAt, payload: payload)
        } else {
            return
        }
        DispatchQueue.main.async {
            guard incoming.isValid(),
                  incoming.sentAt > (self.snapshot?.sentAt ?? .distantPast) else { return }
            WatchSharedReading.save(incoming)
            self.snapshot = incoming
            self.payload = incoming.payload
        }
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        receive(session.receivedApplicationContext)
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        receive(applicationContext)
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        receive(message)
    }
}
