import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct GlucoseHomeView: View {
    @StateObject private var store = GlucoseStore.shared
    @ObservedObject private var sender = WatchReadingSender.shared
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Toggle("Demo", isOn: $store.isDemo)
                        .disabled(store.isRefreshing)
                    if store.isDemo {
                        Text("DEMO • TEST VERİSİ")
                            .font(.caption.bold())
                            .foregroundStyle(.orange)
                        Picker("Demo modu", selection: $store.mode) {
                            ForEach(DemoGlucose.Mode.allCases) { mode in
                                Text(mode.title).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                    } else {
                        Toggle("Pompa saati İstanbul (UTC+3)", isOn: $store.useIstanbulPumpTime)
                            .disabled(store.isRefreshing)
                        Button("Mac oturum dosyasını aktar") { store.isImportingSession = true }
                            .disabled(store.isRefreshing)
                        if store.hasSession {
                            if UIApplication.shared.backgroundRefreshStatus != .available {
                                Text("Arka planda yenileme kullanılamıyor. Yeni ölçüm için uygulamayı açın.")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                            Button("Bağlantıyı kes", role: .destructive) { store.disconnect() }
                                .disabled(store.isRefreshing)
                        }
                    }

                    if let payload = store.payload {
                        let reading = payload.reading
                        TimelineView(.periodic(from: .now, by: 15)) { context in
                            Text(reading.isStale(at: context.date) ? "ESKİ VERİ" : payload.isDemo ? "Son demo değeri" : "Son CareLink ölçümü")
                                .font(.headline)
                        }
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

                    Button("Yenile") { Task { await store.refresh() } }
                        .disabled(store.isRefreshing || (!store.hasSession && !store.isDemo))
                    if store.isRefreshing { ProgressView() }
                    if let message = store.message, !store.isDemo {
                        Text(message).font(.footnote).foregroundStyle(.secondary)
                    }
                    if !store.isDemo && !store.hasSession {
                        Text("CareLink oturumu bağlı değil.").font(.footnote).foregroundStyle(.secondary)
                    }

                    NavigationLink("Tanılama") {
                        RefreshDiagnosticsView(store: store, sender: sender)
                    }

                    Text("Yalnızca görüntüleme prototipi. Tedavi kararlarında resmî CareLink ve pompa verilerini kullanın.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding()
            }
            .navigationTitle("CareLink Watch")
            .fileImporter(isPresented: $store.isImportingSession, allowedContentTypes: [.json]) { result in
                switch result {
                case .success(let url):
                    store.importSession(url)
                    Task { await store.refresh() }
                case .failure:
                    store.message = CareLinkError.invalidSession.message
                }
            }
            .onChange(of: scenePhase, initial: true) { _, phase in
                switch phase {
                case .active: store.recordScenePhase("Etkin", isActive: true)
                case .inactive: store.recordScenePhase("Etkin değil", isActive: false)
                case .background: store.recordScenePhase("Arka planda", isActive: false)
                @unknown default: store.recordScenePhase("Bilinmiyor", isActive: false)
                }
            }
            .task(id: scenePhase) {
                guard scenePhase == .active else { return }
                await store.refreshWhileActive()
            }
        }
    }
}

private struct RefreshDiagnosticsView: View {
    @ObservedObject var store: GlucoseStore
    @ObservedObject var sender: WatchReadingSender

    var body: some View {
        List {
            ForEach(["Görev kaydı", "Planlama", "Arka plan görevi", "CareLink sorgusu",
                     "Arka plan sonucu", "iOS'a bildirilen sonuç", "Son iOS süre sonu",
                     "Son ön plana geliş", "Son sahne durumu", "Ön plan sorgusu", "Son başarılı CareLink sorgusu"], id: \.self) { label in
                LabeledContent(label, value: store.diagnostics[label] ?? "Kayıt yok")
            }
            LabeledContent("Son süre sonu bildirimi", value: UserDefaults.standard.string(forKey: "lastExpirationCallback") ?? "Kayıt yok")
            LabeledContent("Son Watch kuyruğu", value: sender.lastQueued)
        }
        .navigationTitle("Tanılama")
    }
}

@main
struct CareLinkWatchPhoneApp: App {
    @UIApplicationDelegateAdaptor(RefreshAppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup { GlucoseHomeView().onAppear { WatchReadingSender.shared.start() } }
    }
}
