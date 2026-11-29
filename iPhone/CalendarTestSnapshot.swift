import Foundation

struct CalendarTestSnapshot {
    let title: String
    let start: Date
    let end: Date

    init?(reading: GlucoseReading, now: Date) {
        guard reading.freshness(at: now) != .futureTimestamp else { return nil }

        // Schedule an upcoming event. Fresh snapshots end at the reading’s freshness cutoff.
        start = now.addingTimeInterval(30)
        let stale = reading.isStale(at: start)
        let time = reading.measuredAt.formatted(date: .omitted, time: .shortened)
        title = "\(stale ? "ESKİ " : "")\(reading.valueMgDl) \(reading.trend.symbol) · \(time)"
        end = stale ? start.addingTimeInterval(10 * 60) : reading.staleAt
    }
}
