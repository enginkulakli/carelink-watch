import BackgroundTasks
import Combine
import Foundation
import os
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

    private func record(_ label: String, _ detail: String, at date: Date = .now) {
        diagnostics[label] = "\(date.formatted(.iso8601.time(includingFractionalSeconds: true))) · \(detail)"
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
    private var refreshWaiters = [CheckedContinuation<Bool, Never>]()
    private var submissionGeneration = 0
    private var isCheckingSchedule = false
    private var activeBackgroundRuns: [String] = []
    private var lastActivationUptime: TimeInterval?

    private var appState: String {
        switch UIApplication.shared.applicationState {
        case .active: return "etkin"
        case .inactive: return "etkin değil"
        case .background: return "arka planda"
        @unknown default: return "bilinmiyor"
        }
    }

    func recordScenePhase(_ phase: String, isActive: Bool) {
        let runs = activeBackgroundRuns.isEmpty ? "yok" : activeBackgroundRuns.joined(separator: ", ")
        record("Son sahne durumu", "\(phase) · etkin BG görevi: \(runs)")
        if isActive {
            lastActivationUptime = ProcessInfo.processInfo.systemUptime
            record("Son ön plana geliş", "Etkin · etkin BG görevi: \(runs)")
        }
    }

    func beginBackgroundRun(_ id: String) {
        activeBackgroundRuns.append(id)
        record("Arka plan görevi", "\(id) · iOS teslim etti · \(appState)")
    }

    func completeBackgroundRun(_ id: String, success: Bool, elapsed: TimeInterval) {
        activeBackgroundRuns.removeAll { $0 == id }
        record("iOS'a bildirilen sonuç", "\(id) · \(success ? "başarılı" : "başarısız") · \(Self.milliseconds(elapsed)) ms")
    }

    func recordExpiration(_ id: String, at date: Date, uptime: TimeInterval, started: TimeInterval) {
        let activation = lastActivationUptime.map { "\(Self.milliseconds(uptime - $0)) ms" } ?? "kayıt yok"
        record("Son iOS süre sonu", "\(id) · \(Self.milliseconds(uptime - started)) ms · süre sonu − ön plan: \(activation) · işlenirken \(appState)", at: date)
    }

    private static func milliseconds(_ interval: TimeInterval) -> Int {
        Int((interval * 1_000).rounded())
    }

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
        _ = await performRefresh(backgroundID: nil)
    }

    private func performRefresh(backgroundID: String?) async -> Bool {
        func recordBackground(_ label: String, _ detail: String) {
            guard let backgroundID else { return }
            record(label, "\(backgroundID) · \(detail)")
        }

        guard !Task.isCancelled else { return false }
        if isRefreshing {
            recordBackground("Arka plan sonucu", "Devam eden sorgu bekleniyor")
            let succeeded = await withCheckedContinuation { refreshWaiters.append($0) }
            guard !Task.isCancelled else { return false }
            if succeeded {
                recordBackground("Arka plan sonucu", "Devam eden sorgu tamamlandı")
                return true
            }
            // A foreground request can be cancelled as the scene moves to the background.
            return await performRefresh(backgroundID: backgroundID)
        }
        if isDemo {
            if backgroundID != nil { recordBackground("Arka plan sonucu", "Demo açık") }
            else { showDemo() }
            return false
        }
        if sessionReadFailed {
            do {
                hasSession = try careLink.hasSession()
                sessionReadFailed = false
            } catch {
                recordBackground("Arka plan sonucu", "Oturum deposu okunamadı")
                return false
            }
        }
        guard hasSession else {
            recordBackground("Arka plan sonucu", sessionReadFailed ? "Oturum deposu okunamadı" : "Oturum yok")
            return false
        }
        WatchReadingSender.shared.start()
        isRefreshing = true
        var succeeded = false
        defer {
            isRefreshing = false
            let waiters = refreshWaiters
            refreshWaiters.removeAll()
            for waiter in waiters { waiter.resume(returning: succeeded) }
        }
        do {
            let zone = useIstanbulPumpTime ? TimeZone(identifier: "Europe/Istanbul") : nil
            recordBackground("CareLink sorgusu", "Başladı")
            let reading = try await careLink.fetch(pumpTimeZone: zone)
            try Task.checkCancellation()
            let updated = GlucosePayload(reading: reading, isDemo: false)
            let isNew = updated.supersedes(payload)
            if backgroundID != nil {
                recordBackground("Son başarılı CareLink sorgusu", reading.measuredAt.formatted(date: .abbreviated, time: .standard))
                recordBackground("Arka plan sonucu", isNew ? "Ölçüm aktarım için hazır" : "Daha yeni ölçüm yok")
            }
            if isNew {
                publish(updated)
            } else if let payload {
                updateWidget(.reading(payload))
            }
            message = nil
            succeeded = true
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
            recordBackground("Arka plan sonucu", failure.message)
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

    func scheduleNextBackgroundRun() {
        if (hasSession || sessionReadFailed), !isDemo { submitBackgroundRequest() }
    }

    func refreshInBackground(_ id: String) async -> Bool {
        return await performRefresh(backgroundID: id)
    }

    func recordRegistration(_ registered: Bool) {
        record("Görev kaydı", registered ? "Kabul edildi" : "Reddedildi")
    }

    private func scheduleBackground() async {
        guard (hasSession || sessionReadFailed), !isDemo, !isCheckingSchedule else { return }
        isCheckingSchedule = true
        let generation = submissionGeneration
        let pending = await BGTaskScheduler.shared.pendingTaskRequests()
        isCheckingSchedule = false
        guard (hasSession || sessionReadFailed), !isDemo else { return }
        guard generation == submissionGeneration else { return }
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
            submissionGeneration += 1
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
        WatchReadingSender.shared.start()
        GlucoseStore.shared.recordRegistration(registered)
        return true
    }

    private func handle(_ task: BGAppRefreshTask) {
        let id = String(UUID().uuidString.prefix(8))
        let started = ProcessInfo.processInfo.systemUptime
        let completed = OSAllocatedUnfairLock(initialState: false)
        let store = GlucoseStore.shared
        store.beginBackgroundRun(id)
        store.scheduleNextBackgroundRun()

        @Sendable func claimCompletion() -> Bool {
            completed.withLock { claimed in
                guard !claimed else { return false }
                claimed = true
                return true
            }
        }

        let work = Task { @MainActor in
            let success = await store.refreshInBackground(id)
            guard claimCompletion() else { return }
            task.expirationHandler = nil
            store.completeBackgroundRun(id, success: success, elapsed: ProcessInfo.processInfo.systemUptime - started)
            task.setTaskCompleted(success: success)
        }
        task.expirationHandler = {
            let uptime = ProcessInfo.processInfo.systemUptime
            let date = Date.now
            guard claimCompletion() else { return }
            work.cancel()
            let elapsedMS = Int(((uptime - started) * 1000).rounded())
            UserDefaults.standard.set("\(id) · \(date.formatted(.iso8601.time(includingFractionalSeconds: true))) · \(elapsedMS) ms", forKey: "lastExpirationCallback")
            task.setTaskCompleted(success: false)
            DispatchQueue.main.async {
                store.recordExpiration(id, at: date, uptime: uptime, started: started)
                store.completeBackgroundRun(id, success: false, elapsed: uptime - started)
            }
        }
    }
}
