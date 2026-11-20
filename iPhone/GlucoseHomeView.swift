import SwiftUI

struct GlucoseHomeView: View {
    @StateObject private var store = GlucoseStore()

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Text("DEMO • GERÇEK CARELINK VERİSİ DEĞİL")
                    .font(.caption.bold())
                    .foregroundStyle(.orange)

                if let reading = store.reading {
                    Text(reading.isStale ? "ESKİ VERİ" : "Son glikoz ölçümü")
                        .font(.headline)
                    HStack(alignment: .firstTextBaseline) {
                        Text("\(reading.valueMgDl)")
                            .font(.system(size: 64, weight: .bold, design: .rounded))
                        Text("mg/dL").font(.headline)
                        Text(reading.trend.symbol).font(.largeTitle)
                    }
                    Text("Ölçüm: \(reading.measuredAt.formatted(date: .abbreviated, time: .shortened))")
                        .font(.caption)
                } else {
                    ContentUnavailableView("Henüz ölçüm yok", systemImage: "waveform.path.ecg")
                }

                if let errorMessage = store.errorMessage {
                    Text(errorMessage).foregroundStyle(.red)
                }

                Button("Yenile") {
                    Task { await store.refresh() }
                }
                .disabled(store.loading)

                Text("Yalnızca görüntüleme prototipi. Tedavi kararlarında resmî CareLink ve pompa verilerini kullanın.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding()
            .navigationTitle("CareLink Watch")
            .task { await store.refresh() }
        }
    }
}

@main
struct CareLinkWatchPhoneApp: App {
    var body: some Scene {
        WindowGroup { GlucoseHomeView().onAppear { WatchReadingSender.shared.start() } }
    }
}
