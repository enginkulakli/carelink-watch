import Combine
import Foundation
import OSLog
import WatchConnectivity

/// Keeps the latest snapshot until the WatchConnectivity session is ready.
final class WatchReadingSender: NSObject, ObservableObject, WCSessionDelegate {
    static let shared = WatchReadingSender()
    private let log = Logger(subsystem: "com.enginkulakli.carelinkwatch", category: "WatchSync")
    @Published private(set) var lastQueued = UserDefaults.standard.string(forKey: "lastWatchQueueDiagnostic") ?? "Kayıt yok"
    private var pendingPayload: Data?

    func start() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = self
        if session.activationState != .activated { session.activate() }
        flushIfReady()
    }

    func send(_ payload: GlucosePayload?) {
        guard WCSession.isSupported() else { return }
        pendingPayload = try? JSONEncoder().encode(GlucoseSnapshot(sentAt: .now, payload: payload))
        start()
    }

    private func flushIfReady() {
        let session = WCSession.default
        guard session.activationState == .activated,
              session.isPaired, session.isWatchAppInstalled,
              let data = pendingPayload else { return }
        let context = ["glucoseSnapshot": data]
        if session.isReachable {
            session.sendMessage(context, replyHandler: nil, errorHandler: nil)
        }
        do {
            try session.updateApplicationContext(context)
            pendingPayload = nil
            let measurement = (try? JSONDecoder().decode(GlucoseSnapshot.self, from: data))?.payload?.reading.measuredAt
            let stamp = measurement?.formatted(date: .abbreviated, time: .standard) ?? "Ölçüm yok"
            lastQueued = "\(Date.now.formatted(date: .abbreviated, time: .standard)) · \(stamp)"
            UserDefaults.standard.set(lastQueued, forKey: "lastWatchQueueDiagnostic")
            log.notice("Latest snapshot queued for Watch; measurement: \(stamp, privacy: .public)")
        } catch {
            // Retain the latest snapshot for a later attempt.
            log.error("Could not queue latest snapshot for Watch")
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
