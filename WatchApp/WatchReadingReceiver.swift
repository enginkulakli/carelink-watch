import Foundation
import Combine
import WatchConnectivity

final class WatchReadingReceiver: NSObject, ObservableObject, WCSessionDelegate {
    static let shared = WatchReadingReceiver()
    @Published private(set) var payload: GlucosePayload? = WatchSharedReading.load(forWatchApp: true)

    @Published private(set) var diagnostics = WatchDiagnostics.load()

    private var snapshot = WatchSharedReading.latest(forWatchApp: true)

    func start() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = self
        if session.activationState != .activated { session.activate() }
    }

    private func receive(
        _ context: [String: Any],
        via event: WatchDiagnostics.Event,
        activationFailed: Bool = false
    ) {
        let receivedAt = Date()
        let isEmpty = context.isEmpty
        let decoder = JSONDecoder()
        let incoming: GlucoseSnapshot?
        if let data = context["glucoseSnapshot"] as? Data,
           let updated = try? decoder.decode(GlucoseSnapshot.self, from: data) {
            incoming = updated
        } else if let data = context["glucosePayload"] as? Data,
                  let payload = try? decoder.decode(GlucosePayload.self, from: data) {
            incoming = GlucoseSnapshot(sentAt: payload.receivedAt, payload: payload)
        } else {
            incoming = nil
        }
        DispatchQueue.main.async {
            var diagnostics = self.diagnostics
            diagnostics.event = event
            diagnostics.eventAt = receivedAt
            if event == .cachedContext {
                diagnostics.activationFailed = activationFailed
            }

            if let incoming, incoming.isValid() {
                if incoming.sentAt > (self.snapshot?.sentAt ?? .distantPast) {
                    diagnostics.receivedAt = receivedAt
                    diagnostics.deliveryMethod = event
                    do {
                        if let reloadAt = try WatchSharedReading.save(incoming) {
                            diagnostics.reloadRequestedAt = reloadAt
                        }
                        diagnostics.outcome = .accepted
                    } catch {
                        diagnostics.outcome = .saveFailed
                    }
                    self.snapshot = incoming
                    self.payload = incoming.payload
                } else {
                    diagnostics.outcome = .duplicate
                }
            } else {
                diagnostics.outcome = event == .cachedContext && isEmpty ? .noContext : .invalid
            }

            diagnostics.save()
            self.diagnostics = diagnostics
        }
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        receive(
            session.receivedApplicationContext,
            via: .cachedContext,
            activationFailed: error != nil || activationState != .activated
        )
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        receive(applicationContext, via: .applicationContext)
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        receive(message, via: .message)
    }
}
