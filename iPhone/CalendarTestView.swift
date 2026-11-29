import EventKit
import SwiftUI
import UIKit

struct CalendarTestView: View {
    @ObservedObject var store: GlucoseStore
    @ObservedObject private var calendar = CalendarTestStore.shared
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL

    var body: some View {
        GroupBox("Takvim komplikasyonu testi") {
            VStack(alignment: .leading, spacing: 12) {
                Text("Takvim uygulamasında paylaşılmayan “CareLink Test” adlı bir iCloud takvimi oluşturun. Ölçüm etkinlik başlığında görünür ve iCloud üzerinden eşzamanlanabilir.")
                    .font(.footnote)
                if calendar.hasAccess {
                    Menu {
                        ForEach(calendar.choices, id: \.calendarIdentifier) { choice in
                            Button("\(choice.title) · \(choice.source.title)") {
                                calendar.select(choice)
                            }
                        }
                        if calendar.selected != nil {
                            Button("Takvim seçimini kaldır") { calendar.clearSelection() }
                        }
                        Button("Takvimleri yeniden yükle") { calendar.reload() }
                    } label: {
                        Text(calendar.selected.map { "\($0.title) · \($0.source.title)" } ?? "Test takvimi seç")
                    }
                    if calendar.choices.isEmpty {
                        Text("Yazılabilir “CareLink Test” takvimi bulunamadı.")
                            .font(.footnote)
                    }
                    #if CALENDAR_POC
                    if calendar.selected != nil {
                        Text("Yeni CareLink ölçümleri seçili takvime otomatik yazılır. Arka plan yenilemesini iOS zamanlar.")
                            .font(.footnote)
                    }
                    #endif
                    Button("Takvime test ölçümü yaz") {
                        guard let reading = liveReading else { return }
                        calendar.write(reading)
                    }
                    .disabled(calendar.selected == nil || liveReading == nil || store.isRefreshing)
                    Button("Test etkinliklerini sil", role: .destructive) { calendar.cleanUp() }
                        .disabled(calendar.selected == nil)
                    if liveReading == nil {
                        Text("Yazmak için Demo’yu kapatın ve gerçek bir CareLink ölçümü alın.")
                            .font(.footnote)
                    }
                } else if calendar.needsSettings {
                    Text("Takvim erişimi kapalı veya kısıtlı. Ayarlar’da Takvim için Tam Erişim’i kontrol edin.")
                        .font(.footnote)
                    Button("Ayarlar’ı aç") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                } else {
                    Button("Takvim erişimi iste") { Task { await calendar.requestAccess() } }
                        .disabled(calendar.isRequesting)
                }
                if let message = calendar.message {
                    Text(message).font(.footnote)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .task(id: scenePhase) {
            if scenePhase == .active { calendar.reload() }
        }
    }

    private var liveReading: GlucoseReading? {
        guard !store.isDemo, store.hasSession, let payload = store.payload, !payload.isDemo else { return nil }
        return payload.reading
    }
}
