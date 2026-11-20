import Foundation

struct GlucoseReading: Codable, Equatable {
    let valueMgDl: Int
    let trend: GlucoseTrend
    let measuredAt: Date

    var isStale: Bool {
        Date().timeIntervalSince(measuredAt) > 15 * 60
    }
}

enum GlucoseTrend: String, Codable {
    case risingFast, rising, stable, falling, fallingFast, unknown

    var symbol: String {
        switch self {
        case .risingFast: return "↑↑"
        case .rising: return "↗"
        case .stable: return "→"
        case .falling: return "↘"
        case .fallingFast: return "↓↓"
        case .unknown: return "?"
        }
    }
}

enum DemoGlucose {
    static let reading = GlucoseReading(
        valueMgDl: 112,
        trend: .stable,
        measuredAt: Date()
    )
}
