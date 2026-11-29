import Foundation
import Combine
import WatchConnectivity
import WatchKit

final class WatchReadingReceiver: NSObject, ObservableObject, WCSessionDelegate {
    static let shared = WatchReadingReceiver()
    @Published private(set) var payload: GlucosePayload? = WatchSharedReading.load(forWatchApp: true)

    @Published private(set) var diagnostics = WatchDiagnostics.load()

    private var snapshot = WatchSharedReading.latest(forWatchApp: true)

    private var tasks = Set<WKWatchConnectivityRefreshBackgroundTask>()
    private var observations = [NSKeyValueObservation]()

    func handle(_ tasks: Set<WKRefreshBackgroundTask>) {
        for task in tasks {
            if let connectivity = task as? WKWatchConnectivityRefreshBackgroundTask {
                self.tasks.insert(connectivity)
                connectivity.expirationHandler = { [weak self, weak connectivity] in
                    DispatchQueue.main.async {
                        guard let self, let connectivity, self.tasks.remove(connectivity) != nil else { return }
                        connectivity.setTaskCompletedWithSnapshot(false)
                    }
                }
            } else {
                task.setTaskCompletedWithSnapshot(false)
            }
        }
        start()
        finishDeliveredTasks()
    }

    private func finishDeliveredTasks() {
        let session = WCSession.default
        guard session.activationState == .activated, !session.hasContentPending else { return }
        completeTasks()
    }

    private func completeTasks() {
        for task in tasks {
            task.expirationHandler = nil
            task.setTaskCompletedWithSnapshot(false)
        }
        tasks.removeAll()
    }

    func start() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        if observations.isEmpty {
            observations = [session.observe(\.hasContentPending, options: [.new]) { _, _ in
                DispatchQueue.main.async { self.finishDeliveredTasks() }
            }]
        }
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
        let apply = {
            var diagnostics = self.diagnostics
            diagnostics.event = event
            diagnostics.eventAt = receivedAt
            if event == .cachedContext {
                diagnostics.activationFailed = activationFailed
            }

            if let incoming, incoming.isValid() {
                if incoming.shouldReplace(self.snapshot) {
                    do {
                        if let reloadAt = try WatchSharedReading.save(incoming) {
                            diagnostics.reloadRequestedAt = reloadAt
                        }
                        if WKApplication.shared().applicationState == .background {
                            diagnostics.backgroundReceipt = receivedAt
                            diagnostics.backgroundMeasurement = incoming.payload?.reading.measuredAt
                        }
                        diagnostics.receivedAt = receivedAt
                        diagnostics.deliveryMethod = event
                        self.snapshot = incoming
                        self.payload = incoming.payload
                        diagnostics.outcome = .accepted
                    } catch {
                        diagnostics.outcome = .saveFailed
                    }
                } else {
                    diagnostics.outcome = .duplicate
                }
            } else {
                diagnostics.outcome = event == .cachedContext && isEmpty ? .noContext : .invalid
            }

            diagnostics.save()
            self.diagnostics = diagnostics
        }
        // Finish storage before returning the delegate callback to WatchConnectivity.
        if Thread.isMainThread { apply() } else { DispatchQueue.main.sync(execute: apply) }
        DispatchQueue.main.async {
            if activationFailed { self.completeTasks() } else { self.finishDeliveredTasks() }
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

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any]) {
        receive(userInfo, via: .userInfo)
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        receive(message, via: .message)
    }
}
