import Foundation

/// Versioned payload shared between iPhone and Apple Watch.
struct GlucosePayload: Codable {
    let version: Int
    let reading: GlucoseReading
    let receivedAt: Date

    init(reading: GlucoseReading, receivedAt: Date = Date()) {
        self.version = 1
        self.reading = reading
        self.receivedAt = receivedAt
    }
}
