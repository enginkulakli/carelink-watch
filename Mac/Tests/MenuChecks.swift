import Foundation

@main
struct MenuChecks {
    static func main() throws {
        let now = Date(timeIntervalSince1970: 1704069300) // 00:35 UTC
        for (code, arrows) in [("UP", "↑"), ("UP_DOUBLE", "↑↑"), ("UP_TRIPLE", "↑↑↑"),
                               ("DOWN", "↓"), ("DOWN_DOUBLE", "↓↓"), ("DOWN_TRIPLE", "↓↓↓"),
                               ("FLAT", ""), ("unexpected", ""), ("", "")] {
            var payload: [String: Any] = ["lastSG": ["sg": 124, "timestamp": "2024-01-01T00:35:00Z"]]
            if !code.isEmpty { payload["lastSGTrend"] = code }
            let expected = arrows.isEmpty ? "124 03:35" : "124 \(arrows) 03:35"
            for layout in [payload, ["patientData": payload]] {
                let data = try JSONSerialization.data(withJSONObject: layout)
                for age in [0.0, 900.0] {
                    let reading = try CareLinkReadingDecoder.decode(data, source: CareLinkReadingDecoder.euCarePartnerV13,
                        pumpTimeZone: nil, now: now.addingTimeInterval(age))
                    precondition(GlucoseReading.label(reading) == expected)
                    precondition(reading.isStale(at: now.addingTimeInterval(age)) == (age >= 900))
                    let offline = GlucoseReading.afterFailure(URLError(.notConnectedToInternet), previous: reading)
                    precondition(GlucoseReading.label(offline) == expected)
                    do {
                        _ = try CareLinkReadingDecoder.decode(Data("{}".utf8), source: CareLinkReadingDecoder.euCarePartnerV13, pumpTimeZone: nil)
                        fatalError("Accepted missing sample")
                    } catch {
                        precondition(GlucoseReading.label(GlucoseReading.afterFailure(error, previous: reading)) == "Veri yok")
                    }
                }
            }
        }
        precondition(GlucoseReading.label(nil) == "Veri yok")
        print("Menu checks passed")
    }
}
