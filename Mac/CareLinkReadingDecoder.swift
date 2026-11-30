import Foundation

struct GlucoseReading {
    let valueMgDl: Int
    let arrows: String
    let measuredAt: Date

    func isStale(at date: Date) -> Bool {
        date.timeIntervalSince(measuredAt) >= 900
    }

    private static let clock: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "Europe/Istanbul")
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    var time: String { Self.clock.string(from: measuredAt) }

    static func label(_ reading: Self?) -> String {
        guard let reading else { return "Veri yok" }
        return [String(reading.valueMgDl), reading.arrows, reading.time]
            .filter { !$0.isEmpty }.joined(separator: " ")
    }

    static func afterFailure(_ error: Error, previous: Self?) -> Self? {
        switch error as? CareLinkError {
        case .invalidReading, .unverifiedUnit: return nil
        default: return previous
        }
    }
}

enum CareLinkReadingDecoder {
    static let euCarePartnerV13 = "https://clcloud.minimed.eu/connect/carepartner/v13/display/message"

    private struct Envelope: Decodable { let patientData: SensorData }
    private struct SensorData: Decodable {
        let lastSG: Sample
        let lastSGTrend: String?
    }
    private struct Sample: Decodable {
        let sg: Int
        let timestamp: String?
        let datetime: String?
    }

    static func decode(
        _ data: Data, source: String, pumpTimeZone: TimeZone?, now: Date = .now
    ) throws -> GlucoseReading {
        // EU CarePartner v13 sends raw SG in mg/dL. bgUnits describes account display.
        // See docs/CARELINK_INTEGRATION.md for the observed endpoint behavior.
        guard source == euCarePartnerV13 else { throw CareLinkError.unverifiedUnit }

        let decoder = JSONDecoder()
        let response: SensorData
        do {
            if let envelope = try? decoder.decode(Envelope.self, from: data) {
                response = envelope.patientData
            } else {
                response = try decoder.decode(SensorData.self, from: data)
            }
        } catch {
            throw CareLinkError.invalidReading
        }
        let sample = response.lastSG
        guard (40...400).contains(sample.sg),
              let time = sample.timestamp ?? sample.datetime,
              let measuredAt = date(time, pumpTimeZone: pumpTimeZone),
              measuredAt <= now.addingTimeInterval(60) else { throw CareLinkError.invalidReading }
        let arrows = ["UP": "↑", "UP_DOUBLE": "↑↑", "UP_TRIPLE": "↑↑↑",
                      "DOWN": "↓", "DOWN_DOUBLE": "↓↓", "DOWN_TRIPLE": "↓↓↓"]
        return GlucoseReading(valueMgDl: sample.sg, arrows: arrows[response.lastSGTrend ?? ""] ?? "",
                              measuredAt: measuredAt)
    }

    private static func date(_ value: String, pumpTimeZone: TimeZone?) -> Date? {
        if value.range(of: #"(Z|[+-]\d{2}:?\d{2})$"#, options: .regularExpression) != nil {
            let normalized = value.replacingOccurrences(of: #"([+-]\d{2})(\d{2})$"#, with: "$1:$2", options: .regularExpression)
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = formatter.date(from: normalized) { return date }
            formatter.formatOptions = [.withInternetDateTime]
            return formatter.date(from: normalized)
        }
        guard let pumpTimeZone else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = pumpTimeZone
        formatter.isLenient = false
        for format in ["yyyy-MM-dd'T'HH:mm:ss.SSS", "yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd HH:mm:ss"] {
            formatter.dateFormat = format
            if let date = formatter.date(from: value), formatter.string(from: date) == value { return date }
        }
        return nil
    }
}
