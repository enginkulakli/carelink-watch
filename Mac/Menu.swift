import SwiftUI
import AppKit
import UniformTypeIdentifiers

@MainActor
final class Monitor: NSObject, ObservableObject {
    @Published var now = Date()
    @Published var reading: GlucoseReading?
    @Published var status = "Oturum dosyanızı seçin"
    @Published var busy = false
    @Published private(set) var lastAttempt: Date?
    @Published private(set) var lastSuccess: Date?
    @Published private(set) var trigger = ""
    @Published private(set) var next = Date.distantPast
    @Published private(set) var synchronized = false
    private var retries = 0
    private var estimatedInterval: TimeInterval = 300

    private var uploadGrace: TimeInterval {
        let value = UserDefaults.standard.object(forKey: "UploadGraceSeconds") as? NSNumber
        return min(60, max(0, value?.doubleValue ?? 10))
    }

    private func plan(for measured: Date, previous: Date?, at now: Date) {
        if previous.map({ measured > $0 }) ?? true {
            retries = 0
            let gap = previous.map { measured.timeIntervalSince($0) } ?? 300
            // Only adjacent, near-five-minute samples inform the estimate.
            estimatedInterval = (270...330).contains(gap) ? gap : 300
        }
        let anchor = max(measured, previous ?? measured)
        let expected = anchor.addingTimeInterval(estimatedInterval + uploadGrace)
        synchronized = true
        if expected > now {
            next = expected
        } else if now.timeIntervalSince(expected) < 120 && retries < 2 {
            retries += 1
            next = now.addingTimeInterval(retries == 1 ? 25 : 50)
        } else {
            synchronized = false
            next = now.addingTimeInterval(300)
        }
    }

    private var lastStart = Date.distantPast
    private var delay: TimeInterval = 60
    private let auth = CareLinkAuthCoordinator()

    override init() {
        super.init()
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(wake),
            name: NSWorkspace.didWakeNotification, object: nil)
        let timer = Timer(timeInterval: 5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        refresh(source: "Başlangıç")
    }

    @objc private func wake() {
        now = Date()
        if now >= next { refresh(source: "Uyanma") }
    }

    private func tick() {
        now = Date()
        if now >= next { refresh(source: "Otomatik") }
    }

    var label: String {
        GlucoseReading.label(reading)
    }

    func refresh(source: String = "Manuel") {
        guard !busy, Date().timeIntervalSince(lastStart) >= 10 else { return }
        lastStart = Date()
        busy = true
        Task {
            defer { busy = false }
            do {
                guard try auth.hasSession() else {
                    status = "Oturum dosyanızı seçin"
                    next = .distantFuture
                    return
                }
                lastAttempt = Date()
                trigger = source
                status = "Sorgulanıyor…"
                let result = try await auth.fetch(pumpTimeZone: TimeZone(identifier: "Europe/Istanbul"))
                let previous = reading?.measuredAt
                if result.measuredAt >= (previous ?? .distantPast) { reading = result }
                now = Date()
                lastSuccess = now
                status = previous.map { result.measuredAt <= $0 } == true ? "Bağlı · yeni ölçüm yok" : "Bağlı"
                delay = 60
                plan(for: result.measuredAt, previous: previous, at: now)
            } catch {
                synchronized = false
                reading = GlucoseReading.afterFailure(error, previous: reading)
                status = (error as? CareLinkError)?.message ?? "Bağlantı veya Anahtar Zinciri hatası"
                if let issue = error as? CareLinkError, [.expired, .invalidSession].contains(issue) {
                    next = .distantFuture
                } else if let issue = error as? CareLinkError, [.invalidReading, .unverifiedUnit].contains(issue) {
                    next = Date().addingTimeInterval(300)
                    delay = 60
                } else {
                    status += " · \(Int(delay / 60)) dk sonra tekrar"
                    next = Date().addingTimeInterval(delay)
                    delay = min(delay * 2, 900)
                }
            }
        }
    }

    func pickSession() {
        guard !busy else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        NSApp.activate(ignoringOtherApps: true)
        busy = true
        let result = panel.runModal()
        busy = false
        guard result == .OK, let url = panel.url else { return }
        do {
            try auth.importSession(url)
            reading = nil
            lastAttempt = nil
            lastSuccess = nil
            delay = 60
            lastStart = .distantPast
            refresh()
        } catch { status = "Dosya okunamadı veya oturum kaydedilemedi" }
    }
}

@main
struct CareLinkMenu: App {
    @StateObject private var monitor = Monitor()
    var body: some Scene {
        MenuBarExtra {
            if let r = monitor.reading {
                Text("\(r.valueMgDl) mg/dL  \(r.arrows)")
                Text("Ölçüm: \(r.time)")
                Text("Sensör ölçümü: \(max(0, Int(monitor.now.timeIntervalSince(r.measuredAt) / 60))) dakika önce")
                if r.isStale(at: monitor.now) { Text("Ölçüm güncel değil") }
            }
            Text(monitor.status)
            Divider()
            Menu("Sorgu bilgileri") {
                Text(monitor.synchronized ? "Sensöre senkronize" : "Standart aralık")
                if let reading = monitor.reading {
                    Text("Son sensör ölçümü: \(reading.time)")
                } else { Text("Son sensör ölçümü: Veri yok") }
                if let attempt = monitor.lastAttempt {
                    Text("Son deneme (\(monitor.trigger)): \(attempt.formatted(date: .abbreviated, time: .standard))")
                } else { Text("Henüz sorgu yapılmadı") }
                if let success = monitor.lastSuccess {
                    Text("Son başarılı sorgu: \(success.formatted(date: .abbreviated, time: .standard))")
                } else { Text("Henüz başarılı sorgu yok") }
                if monitor.busy { Text("İşlem sürüyor") }
                else if monitor.next == .distantFuture { Text("Otomatik sorgu için oturum gerekli") }
                else { Text("Planlanan sorgu: \(monitor.next.formatted(date: .abbreviated, time: .standard))") }
            }
            Button("Şimdi yenile") { monitor.refresh() }.disabled(monitor.busy)
            Button("CareLink oturumunu içe aktar…") { monitor.pickSession() }.disabled(monitor.busy)
            Text("Yardımcı gösterge · Alarmlar için pompayı kullanın")
            Button("Çık") { NSApp.terminate(nil) }
        } label: { Text(monitor.label) }
    }
}
