import BackgroundTasks
import Combine
import Foundation
import OSLog
import UIKit
import WidgetKit

@MainActor
final class GlucoseStore: ObservableObject {
    static let shared = GlucoseStore()
    static let refreshID = "com.enginkulakli.carelinkwatch.refresh"
    private static let interval = 300.0
    private static let log = Logger(subsystem: "com.enginkulakli.carelinkwatch", category: "BackgroundRefresh")

    @Published private(set) var diagnostics = UserDefaults.standard.dictionary(forKey: "refreshDiagnostics") as? [String: String] ?? [:]

    private func record(_ label: String, _ detail: String) {
        diagnostics[label] = "\(Date.now.formatted(date: .abbreviated, time: .standard)) · \(detail)"
        UserDefaults.standard.set(diagnostics, forKey: "refreshDiagnostics")
        Self.log.notice("\(label, privacy: .public): \(detail, privacy: .public)")
    }

    @Published private(set) var payload: GlucosePayload?
    @Published private(set) var hasSession = false
    @Published private(set) var isRefreshing = false
    @Published var message: String?
    @Published var isImportingSession = false
    @Published var isDemo = false {
        didSet {
            guard isDemo != oldValue else { return }
            publish(nil)
            if isDemo { showDemo() }
        }
    }
    @Published var mode: DemoGlucose.Mode = .fixed {
        didSet {
            step = 0
            if isDemo { showDemo() }
        }
    }
    @Published var useIstanbulPumpTime = UserDefaults.standard.bool(forKey: "istanbulPumpTime") {
        didSet {
            UserDefaults.standard.set(useIstanbulPumpTime, forKey: "istanbulPumpTime")
            if !isDemo { publish(nil) }
        }
    }

    private let careLink = CareLinkAuthCoordinator()
    private var step: UInt = 0
    private var sessionReadFailed = false
    private var isCheckingSchedule = false

    private init() {
        do { hasSession = try careLink.hasSession() }
        catch {
            sessionReadFailed = true
            message = "Güvenli oturum deposu okunamadı."
            updateWidget(.fetchError)
            return
        }
        if !hasSession || PhoneWidgetStorage.load().payload?.isDemo == true {
            updateWidget(.noData)
        }
    }

    func importSession(_ url: URL) {
        guard !isRefreshing else { return }
        do {
            try careLink.importSession(url)
            hasSession = true
            sessionReadFailed = false
            message = nil
            publish(nil)
            isDemo = false
            Task { await scheduleBackground() }
        } catch {
            message = CareLinkError.invalidSession.message
        }
    }

    func disconnect() {
        guard !isRefreshing else { return }
        do {
            try careLink.disconnect()
            hasSession = false
            message = nil
            if !isDemo { publish(nil) }
            BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.refreshID)
        } catch {
            message = "Oturum silinemedi. Yeniden deneyin."
        }
    }

    private func updateWidget(_ state: PhoneWidgetState) {
        // The widget can have a newer measurement than memory after a cold launch.
        if let incoming = state.payload, let stored = PhoneWidgetStorage.load().payload,
           incoming.isDemo == stored.isDemo, incoming.reading.measuredAt < stored.reading.measuredAt {
            return
        }
        if PhoneWidgetStorage.save(state) {
            WidgetCenter.shared.reloadTimelines(ofKind: PhoneWidgetStorage.kind)
        }
    }

    private func publish(_ updated: GlucosePayload?) {
        payload = updated
        WatchReadingSender.shared.send(updated)
        updateWidget(updated.map(PhoneWidgetState.reading) ?? .noData)
    }

    private func showDemo() {
        let reading = DemoGlucose.reading(mode: mode, step: step)
        step &+= 1
        publish(GlucosePayload(reading: reading, isDemo: true))
    }

    func refresh() async {
        _ = await performRefresh(inBackground: false)
    }

    private func performRefresh(inBackground: Bool) async -> Bool {
        guard !Task.isCancelled else { return false }
        guard !isRefreshing else {
            if inBackground { record("Arka plan sonucu", "Başka bir yenileme sürüyor") }
            return false
        }
        if isDemo {
            if inBackground { record("Arka plan sonucu", "Demo açık") }
            else { showDemo() }
            return false
        }
        guard hasSession else {
            if inBackground {
                record("Arka plan sonucu", sessionReadFailed ? "Oturum deposu okunamadı" : "Oturum yok")
            }
            return false
        }
        isRefreshing = true
        defer { isRefreshing = false }
        do {
            let zone = useIstanbulPumpTime ? TimeZone(identifier: "Europe/Istanbul") : nil
            if inBackground { record("CareLink sorgusu", "Başladı") }
            let reading = try await careLink.fetch(pumpTimeZone: zone)
            try Task.checkCancellation()
            let updated = GlucosePayload(reading: reading, isDemo: false)
            let isNew = updated.supersedes(payload)
            if inBackground {
                record("Son başarılı CareLink sorgusu", reading.measuredAt.formatted(date: .abbreviated, time: .standard))
                record("Arka plan sonucu", isNew ? "Ölçüm aktarım için hazır" : "Daha yeni ölçüm yok")
            }
            if isNew {
                publish(updated)
            } else if let payload {
                updateWidget(.reading(payload))
            }
            message = nil
            return true
        } catch {
            guard !Task.isCancelled else { return false }
            let failure = error as? CareLinkError ?? .unavailable
            switch failure {
            case .invalidSession, .followerRequired, .patientSelection, .unverifiedUnit, .invalidReading:
                if payload != nil { publish(nil) }
            case .unavailable, .expired:
                break
            }
            if inBackground { record("Arka plan sonucu", failure.message) }
            updateWidget(.fetchError)
            message = failure.message
            return false
        }
    }

    func refreshWhileActive() async {
        await scheduleBackground()
        while !Task.isCancelled {
            await refresh()
            do { try await Task.sleep(for: .seconds(Self.interval)) }
            catch { return }
        }
    }

    func refreshInBackground() async -> Bool {
        record("Arka plan görevi", "Başladı")
        if hasSession, !isDemo { submitBackgroundRequest() }
        return await performRefresh(inBackground: true)
    }

    func recordRegistration(_ registered: Bool) {
        record("Görev kaydı", registered ? "Kabul edildi" : "Reddedildi")
    }

    func recordExpiration() {
        record("Arka plan sonucu", "iOS görev süresini sonlandırdı")
    }

    private func scheduleBackground() async {
        guard hasSession, !isDemo, !isCheckingSchedule else { return }
        isCheckingSchedule = true
        let pending = await BGTaskScheduler.shared.pendingTaskRequests()
        isCheckingSchedule = false
        guard hasSession, !isDemo else { return }
        if pending.contains(where: { $0.identifier == Self.refreshID }) {
            record("Planlama", "Mevcut istek bekliyor")
            return
        }
        submitBackgroundRequest()
    }

    private func submitBackgroundRequest() {
        let request = BGAppRefreshTaskRequest(identifier: Self.refreshID)
        request.earliestBeginDate = .now.addingTimeInterval(Self.interval)
        let status = UIApplication.shared.backgroundRefreshStatus.rawValue
        do {
            try BGTaskScheduler.shared.submit(request)
            record("Planlama", "Kabul edildi · iOS durumu \(status)")
        } catch {
            let code = (error as NSError).code
            record("Planlama", "Reddedildi · hata \(code) · iOS durumu \(status)")
        }
    }
}

@MainActor
final class RefreshAppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let registered = BGTaskScheduler.shared.register(forTaskWithIdentifier: GlucoseStore.refreshID, using: .main) { task in
            MainActor.assumeIsolated {
                guard let refresh = task as? BGAppRefreshTask else {
                    task.setTaskCompleted(success: false)
                    return
                }
                self.handle(refresh)
            }
        }
        GlucoseStore.shared.recordRegistration(registered)
        return true
    }

    private func handle(_ task: BGAppRefreshTask) {
        var completed = false
        let work = Task { @MainActor in
            let success = await GlucoseStore.shared.refreshInBackground()
            guard !completed else { return }
            completed = true
            task.expirationHandler = nil
            task.setTaskCompleted(success: success)
        }
        task.expirationHandler = {
            DispatchQueue.main.async {
                guard !completed else { return }
                completed = true
                work.cancel()
                GlucoseStore.shared.recordExpiration()
                task.expirationHandler = nil
                task.setTaskCompleted(success: false)
            }
        }
    }
}
