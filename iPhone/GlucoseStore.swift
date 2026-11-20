import Foundation
import Combine

protocol GlucoseDataSource {
    func latestReading() async throws -> GlucoseReading
}

struct DemoGlucoseDataSource: GlucoseDataSource {
    func latestReading() async throws -> GlucoseReading {
        DemoGlucose.reading
    }
}

@MainActor
final class GlucoseStore: ObservableObject {
    @Published private(set) var reading: GlucoseReading?
    @Published private(set) var errorMessage: String?
    @Published private(set) var loading = false

    private let source: GlucoseDataSource

    init(source: GlucoseDataSource = DemoGlucoseDataSource()) {
        self.source = source
    }

    func refresh() async {
        guard !loading else { return }
        loading = true
        defer { loading = false }
        do {
            let updated = try await source.latestReading()
            reading = updated
            WatchReadingSender.shared.send(updated)
            errorMessage = nil
        } catch {
            errorMessage = "Veri alınamadı. CareLink uygulamasını kontrol edin."
        }
    }
}
