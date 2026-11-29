import Foundation

struct GlucoseReading: Codable, Equatable {
    let valueMgDl: Int
    let trend: GlucoseTrend
    let measuredAt: Date

    var staleAt: Date { measuredAt.addingTimeInterval(15 * 60) }

    func isStale(at date: Date = .now) -> Bool {
        date >= staleAt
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
    enum Mode: String, CaseIterable, Identifiable {
        case fixed, varying

        var id: Self { self }

        var title: String {
            switch self {
            case .fixed: return "Sabit 112"
            case .varying: return "Değişken demo"
            }
        }
    }

    private static let samples: [(Int, GlucoseTrend)] = [
        (112, .stable), (127, .rising), (137, .rising), (119, .falling), (103, .falling)
    ]

    static func reading(mode: Mode, step: UInt = 0, at date: Date = .now) -> GlucoseReading {
        let index = mode == .fixed ? 0 : Int(step % UInt(samples.count))
        let (value, trend) = samples[index]
        return GlucoseReading(valueMgDl: value, trend: trend, measuredAt: date)
    }
}
