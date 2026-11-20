import Foundation

/// Versioned transfer envelope. Demo readings must never appear as clinical data.
struct GlucosePayload: Codable {
    let version: Int
    let reading: GlucoseReading
    let receivedAt: Date
    let isDemo: Bool

    init(reading: GlucoseReading, receivedAt: Date = Date(), isDemo: Bool = true) {
        self.version = 1
        self.reading = reading
        self.receivedAt = receivedAt
        self.isDemo = isDemo
    }
}
