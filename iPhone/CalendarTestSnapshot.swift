import Foundation

struct CalendarTestSnapshot {
    enum Timing: String, CaseIterable, Identifiable {
        case standard, upcoming, inProgress

        var id: Self { self }

        var label: String {
            switch self {
            case .standard: "Normal"
            case .upcoming: "Yaklaşan (+5 dk)"
            case .inProgress: "Sürüyor (−1 dk)"
            }
        }
    }

    enum WriteDecision {
        case save, older, alreadyRecorded

        init(reading: GlucoseReading, latest: Date?, eventCount: Int, manual: Bool) {
            if let latest, reading.measuredAt < latest {
                self = .older
            } else if !manual, reading.measuredAt == latest, eventCount == 1 {
                self = .alreadyRecorded
            } else {
                self = .save
            }
        }
    }

    let title: String
    let start: Date
    let end: Date

    init?(reading: GlucoseReading, now: Date, timing: Timing = .standard) {
        guard reading.freshness(at: now) != .futureTimestamp else { return nil }

        switch timing {
        case .standard: start = now.addingTimeInterval(30)
        case .upcoming: start = now.addingTimeInterval(5 * 60)
        case .inProgress: start = now.addingTimeInterval(-60)
        }

        let stale = reading.staleAt <= max(start, now)
        let time = reading.measuredAt.formatted(date: .omitted, time: .shortened)
        let testPrefix = timing == .standard ? "" : "TEST · "
        title = "\(testPrefix)\(stale ? "ESKİ " : "")\(reading.valueMgDl) \(reading.trend.symbol) · \(time)"
        switch timing {
        case .standard: end = stale ? start.addingTimeInterval(10 * 60) : reading.staleAt
        case .upcoming, .inProgress: end = start.addingTimeInterval(30 * 60)
        }
    }

    static func automaticReading(incoming: GlucoseReading, current: GlucosePayload?) -> GlucoseReading? {
        guard current?.isDemo != true else { return nil }
        guard let current else { return incoming }
        guard incoming.measuredAt >= current.reading.measuredAt else { return nil }
        // At the same timestamp, use the reading already shown by the app.
        return current.reading
    }
}
