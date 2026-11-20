import SwiftUI

@main
struct CareLinkWatchApp: App {
    @StateObject private var receiver = WatchReadingReceiver.shared

    init() { WatchReadingReceiver.shared.start() }

    var body: some Scene {
        WindowGroup {
            VStack(spacing: 10) {
                if let payload = receiver.payload {
                    let reading = payload.reading
                    Text(payload.isDemo ? "DEMO • TEST VERİSİ" : (reading.isStale ? "ESKİ VERİ" : "GLİKOZ"))
                        .font(.caption)
                    Text("\(reading.valueMgDl) \(reading.trend.symbol)")
                        .font(.largeTitle.bold())
                    Text(reading.measuredAt, style: .time).font(.caption2)
                } else {
                    Text("Veri bekleniyor").font(.headline)
                    Text("iPhone uygulamasını açın").font(.caption2)
                }
            }
        }
    }
}
