import Foundation
import Combine
import WatchConnectivity

final class WatchReadingReceiver: NSObject, ObservableObject, WCSessionDelegate {
    static let shared = WatchReadingReceiver()
    @Published private(set) var payload: GlucosePayload? = WatchSharedReading.load()

    func start() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = self
        if session.activationState != .activated { session.activate() }
    }

    private func receive(_ context: [String: Any]) {
        guard let data = context["glucosePayload"] as? Data,
              let updated = try? JSONDecoder().decode(GlucosePayload.self, from: data) else { return }
        DispatchQueue.main.async {
            WatchSharedReading.save(updated)
            self.payload = WatchSharedReading.load()
        }
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        receive(session.receivedApplicationContext)
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        receive(applicationContext)
    }
}
