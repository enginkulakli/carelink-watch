import Foundation

enum ReadingFreshness: Equatable {
    case fresh
    case stale
    case futureTimestamp
}

extension GlucoseReading {
    func freshness(at now: Date = Date()) -> ReadingFreshness {
        let age = now.timeIntervalSince(measuredAt)
        if age < -60 { return .futureTimestamp }
        return age > 15 * 60 ? .stale : .fresh
    }
}
