import SwiftUI

struct WatchDiagnosticsView: View {
    @ObservedObject var receiver: WatchReadingReceiver

    var body: some View {
        List {
            Section("Watch teslimatı") {
                dateRow("Son kabul edilen snapshot", receiver.diagnostics.receivedAt)
                dateRow("Son arka plan teslimi", receiver.diagnostics.backgroundReceipt)
                dateRow("Arka planda alınan ölçüm", receiver.diagnostics.backgroundMeasurement)
                dateRow("Ölçüm zamanı", receiver.payload?.reading.measuredAt)
                row("Snapshot aktarımı", receiver.diagnostics.deliveryMethod?.rawValue ?? "Kayıt yok")
                row("Son bağlantı olayı", receiver.diagnostics.event?.rawValue ?? "Kayıt yok")
                dateRow("Olay zamanı", receiver.diagnostics.eventAt)
                if let outcome = receiver.diagnostics.outcome {
                    row("Olay sonucu", outcome.rawValue)
                }
                if receiver.diagnostics.activationFailed {
                    Text("WatchConnectivity oturumu etkinleştirilemedi.")
                        .font(.footnote)
                }
            }

            Section("Kadran komplikasyonu") {
                dateRow("Son yenileme isteği (Watch)", receiver.diagnostics.reloadRequestedAt)
                TimelineView(.periodic(from: .now, by: 5)) { _ in
                    if WatchSharedReading.appGroupAvailable {
                        row("App Group (Watch)", "Kapsayıcı bulundu")
                        timelineRow
                    } else {
                        row("App Group (Watch)", "Erişim yok")
                        row("Son timeline isteği (WidgetKit)", "Paylaşım yok")
                        Text("Watch uygulaması ve uzantı ayrı çalışır. Ücretsiz Personal Team kurulumunda ortak App Group yoksa uzantı tanı kaydını uygulamayla paylaşamaz.")
                            .font(.footnote)
                    }
                }
            }
        }
        .navigationTitle("Tanılama")
    }

    private var timelineRow: some View {
        let title = "Son timeline isteği (WidgetKit)"
        do {
            let receipt = try WatchSharedReading.lastTimelineRequest()
            let latest = WatchSharedReading.latest(forWatchApp: true)
            let matched = receipt?.snapshotSentAt != nil && receipt?.snapshotSentAt == latest?.sentAt
            return row(title, [receipt?.date.formatted(date: .abbreviated, time: .standard) ?? "Kayıt yok",
                               matched ? "Widget son paketi okudu" : "Son paket doğrulanmadı"].joined(separator: " · "))
        } catch {
            return row(title, "Ortak kayıt okunamadı")
        }
    }

    private func dateRow(_ title: String, _ date: Date?) -> some View {
        row(title, date?.formatted(date: .abbreviated, time: .standard) ?? "Kayıt yok")
    }

    private func row(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.body)
        }
        .accessibilityElement(children: .combine)
    }
}
