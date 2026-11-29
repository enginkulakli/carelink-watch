import Foundation

/// Versioned transfer envelope. Demo readings must never appear as clinical data.
struct GlucosePayload: Codable, Equatable {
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

    func isValid(at date: Date = .now) -> Bool {
        version == 1 &&
        (40...400).contains(reading.valueMgDl) &&
        reading.measuredAt <= date.addingTimeInterval(60)
    }

    func supersedes(_ current: GlucosePayload?) -> Bool {
        guard let current else { return true }
        return reading.measuredAt > current.reading.measuredAt
    }

    func timelineDates(from date: Date) -> [Date] {
        reading.staleAt > date ? [date, reading.staleAt] : [date]
    }
}

/// The current display state, including a transition to no reading.
struct GlucoseSnapshot: Codable, Equatable {
    let sentAt: Date
    let payload: GlucosePayload?

    func shouldReplace(_ previous: GlucoseSnapshot?) -> Bool {
        guard let previous else { return true }
        guard sentAt > previous.sentAt else { return false }
        if let payload, let prior = previous.payload, payload.isDemo == prior.isDemo {
            return payload.reading.measuredAt >= prior.reading.measuredAt
        }
        return true
    }

    func isValid(at now: Date = .now) -> Bool {
        sentAt <= now.addingTimeInterval(60) && (payload?.isValid(at: now) ?? true)
    }
}
