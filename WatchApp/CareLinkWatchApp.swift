import SwiftUI

import WatchKit

final class WatchBackgroundDelegate: NSObject, WKApplicationDelegate {
    func handle(_ backgroundTasks: Set<WKRefreshBackgroundTask>) {
        WatchReadingReceiver.shared.handle(backgroundTasks)
    }
}

@main
struct CareLinkWatchApp: App {
    @WKApplicationDelegateAdaptor(WatchBackgroundDelegate.self) private var delegate
    @StateObject private var receiver = WatchReadingReceiver.shared

    init() { WatchReadingReceiver.shared.start() }

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                VStack(spacing: 10) {
                    if let payload = receiver.payload {
                        let reading = payload.reading
                        if payload.isDemo {
                            Text("DEMO • TEST VERİSİ").font(.caption)
                        }
                        TimelineView(.periodic(from: .now, by: 15)) { context in
                            if reading.isStale(at: context.date) {
                                Text("ESKİ VERİ").font(.caption.bold()).foregroundStyle(.orange)
                            }
                        }
                        Text("\(reading.valueMgDl) \(reading.trend.symbol)")
                            .font(.largeTitle.bold())
                        Text("mg/dL").font(.caption2)
                        Text(reading.measuredAt, style: .time).font(.caption2)
                    } else {
                        Text("Veri bekleniyor").font(.headline)
                        Text("iPhone uygulamasını açın").font(.caption2)
                    }
                    NavigationLink("Tanılama") {
                        WatchDiagnosticsView(receiver: receiver)
                    }
                    .font(.footnote)
                }
            }
        }
    }
}
