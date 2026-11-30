import SwiftUI
import AppKit
import UniformTypeIdentifiers

@MainActor
final class Monitor: NSObject, ObservableObject {
    @Published var now = Date()
    @Published var reading: GlucoseReading?
    @Published var status = "Oturum dosyanızı seçin"
    @Published var busy = false
    private var next = Date.distantPast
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
        tick()
    }

    @objc private func wake() {
        now = Date()
        if now >= next { refresh() }
    }

    private func tick() {
        now = Date()
        if now >= next { refresh() }
    }

    var label: String {
        guard let reading else { return "Şeker —" }
        let prefix = reading.isStale(at: now) ? "ESKİ " : ""
        return "\(prefix)\(reading.valueMgDl) \(reading.trend.symbol)"
    }

    func refresh() {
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
                status = "Sorgulanıyor…"
                let result = try await auth.fetch(pumpTimeZone: TimeZone(identifier: "Europe/Istanbul"))
                let previous = reading?.measuredAt
                if result.measuredAt >= (previous ?? .distantPast) { reading = result }
                now = Date()
                status = previous.map { result.measuredAt <= $0 } == true ? "Bağlı · yeni ölçüm yok" : "Bağlı"
                delay = 60
                next = now.addingTimeInterval(300)
            } catch {
                status = (error as? CareLinkError)?.message ?? "Bağlantı veya Anahtar Zinciri hatası"
                if let issue = error as? CareLinkError, [.expired, .invalidSession].contains(issue) {
                    next = .distantFuture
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
                Text("\(r.valueMgDl) mg/dL  \(r.trend.symbol)")
                Text("Ölçüm: \(r.measuredAt.formatted())")
                Text("\(max(0, Int(monitor.now.timeIntervalSince(r.measuredAt) / 60))) dakika önce")
            }
            Text(monitor.status)
            Divider()
            Button("Şimdi yenile") { monitor.refresh() }.disabled(monitor.busy)
            Button("CareLink oturumunu içe aktar…") { monitor.pickSession() }.disabled(monitor.busy)
            Text("Yardımcı gösterge · Alarmlar için pompayı kullanın")
            Button("Çık") { NSApp.terminate(nil) }
        } label: { Text(monitor.label) }
    }
}
