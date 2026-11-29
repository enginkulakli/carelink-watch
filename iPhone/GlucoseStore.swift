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
    private var isCheckingSchedule = false

    private init() {
        do { hasSession = try careLink.hasSession() }
        catch {
            message = "Güvenli oturum deposu okunamadı."
            updateWidget(.fetchError)
            return
        }
        #if !CALENDAR_POC
        if !hasSession || PhoneWidgetStorage.load().payload?.isDemo == true {
            updateWidget(.noData)
        }
        #endif
    }

    func importSession(_ url: URL) {
        guard !isRefreshing else { return }
        do {
            try careLink.importSession(url)
            hasSession = true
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
        #if !CALENDAR_POC
        // The widget can have a newer measurement than memory after a cold launch.
        if let incoming = state.payload, let stored = PhoneWidgetStorage.load().payload,
           incoming.isDemo == stored.isDemo, incoming.reading.measuredAt < stored.reading.measuredAt {
            return
        }
        if PhoneWidgetStorage.save(state) {
            WidgetCenter.shared.reloadTimelines(ofKind: PhoneWidgetStorage.kind)
        }
        #endif
    }

    private func publish(_ updated: GlucosePayload?) {
        payload = updated
        #if !CALENDAR_POC
        WatchReadingSender.shared.send(updated)
        #endif
        updateWidget(updated.map(PhoneWidgetState.reading) ?? .noData)
    }

    private func showDemo() {
        let reading = DemoGlucose.reading(mode: mode, step: step)
        step &+= 1
        publish(GlucosePayload(reading: reading, isDemo: true))
    }

    func refresh() async {
        _ = await fetchAndPublish(inBackground: false)
    }

    private func fetchAndPublish(inBackground: Bool) async -> Bool {
        guard !Task.isCancelled else { return false }
        guard !isRefreshing else {
            if inBackground { Self.log.notice("Background CareLink fetch skipped; another refresh is running") }
            return false
        }
        if isDemo {
            if inBackground { Self.log.notice("Background CareLink fetch skipped; demo enabled") }
            else { showDemo() }
            return false
        }
        guard hasSession else {
            if inBackground { Self.log.notice("Background CareLink fetch skipped; no readable session") }
            return false
        }
        if inBackground { Self.log.notice("Background CareLink fetch started") }
        isRefreshing = true
        defer { isRefreshing = false }
        do {
            let zone = useIstanbulPumpTime ? TimeZone(identifier: "Europe/Istanbul") : nil
            let reading = try await careLink.fetch(pumpTimeZone: zone)
            try Task.checkCancellation()
            let updated = GlucosePayload(reading: reading, isDemo: false)
            if updated.supersedes(payload) {
                publish(updated)
                if inBackground { Self.log.notice("Background refresh published a new snapshot") }
            } else if let payload {
                updateWidget(.reading(payload))
                if inBackground { Self.log.notice("Background refresh received no newer snapshot") }
            }
            if let reading = CalendarTestSnapshot.automaticReading(incoming: reading, current: payload) {
                CalendarTestStore.shared.write(reading, trigger: inBackground ? .background : .foreground)
            } else if inBackground {
                Self.log.notice("Background calendar write skipped; no eligible measurement")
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
            if inBackground { Self.log.notice("Background CareLink fetch failed: \(failure.message, privacy: .public)") }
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
        await fetchAndPublish(inBackground: true)
    }

    func scheduleBackground() async {
        guard hasSession, !isCheckingSchedule else { return }
        isCheckingSchedule = true
        defer { isCheckingSchedule = false }
        let pending = await BGTaskScheduler.shared.pendingTaskRequests()
        guard hasSession else { return }
        if let existing = pending.first(where: { $0.identifier == Self.refreshID }) {
            let earliest = existing.earliestBeginDate?.formatted(.iso8601) ?? "unspecified"
            Self.log.notice("Refresh request already pending; earliest: \(earliest, privacy: .public)")
            return
        }
        let request = BGAppRefreshTaskRequest(identifier: Self.refreshID)
        request.earliestBeginDate = .now.addingTimeInterval(Self.interval)
        let refreshStatus = UIApplication.shared.backgroundRefreshStatus
        let status = refreshStatus.rawValue
        guard refreshStatus == .available else {
            Self.log.notice("Refresh request skipped; background refresh status: \(status, privacy: .public)")
            return
        }
        do {
            try BGTaskScheduler.shared.submit(request)
            let earliest = request.earliestBeginDate?.formatted(.iso8601) ?? "unspecified"
            Self.log.notice("Refresh request accepted; earliest: \(earliest, privacy: .public)")
        } catch {
            let code = (error as NSError).code
            Self.log.error("Refresh request rejected; scheduler code: \(code, privacy: .public), background refresh status: \(status, privacy: .public)")
        }
    }
}


@MainActor
final class RefreshAppDelegate: NSObject, UIApplicationDelegate {
    private static let log = Logger(subsystem: "com.enginkulakli.carelinkwatch", category: "BackgroundRefresh")

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        let registered = BGTaskScheduler.shared.register(forTaskWithIdentifier: GlucoseStore.refreshID, using: .main) { task in
            MainActor.assumeIsolated {
                guard let refresh = task as? BGAppRefreshTask else {
                    task.setTaskCompleted(success: false)
                    return
                }
                self.handle(refresh)
            }
        }
        let bundleID = Bundle.main.bundleIdentifier ?? "unknown"
        Self.log.notice("Refresh handler registered: \(registered, privacy: .public); bundle: \(bundleID, privacy: .public)")
        return true
    }

    private func handle(_ task: BGAppRefreshTask) {
        let id = String(UUID().uuidString.prefix(8))
        let completed = OSAllocatedUnfairLock(initialState: false)
        let log = Self.log
        let state = UIApplication.shared.applicationState.rawValue
        let started = ProcessInfo.processInfo.systemUptime
        log.notice("Background refresh delivered; run: \(id, privacy: .public), app state: \(state, privacy: .public)")

        @Sendable func finish(success: Bool, cancel: (@Sendable () -> Void)? = nil) {
            let claimed = completed.withLock { value in
                guard !value else { return false }
                value = true
                return true
            }
            guard claimed else { return }
            cancel?()
            let expired = cancel != nil
            let elapsed = ProcessInfo.processInfo.systemUptime - started
            task.expirationHandler = nil
            log.notice("Background refresh completed after \(elapsed, privacy: .public)s; run: \(id, privacy: .public), success: \(success, privacy: .public), expired: \(expired, privacy: .public)")
            task.setTaskCompleted(success: success)
        }

        let work = Task { @MainActor in
            let store = GlucoseStore.shared
            await store.scheduleBackground()
            let success = await store.refreshInBackground()
            finish(success: success && !Task.isCancelled)
        }
        task.expirationHandler = {
            finish(success: false) { work.cancel() }
        }
    }
}
