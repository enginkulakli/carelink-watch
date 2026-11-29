import Foundation

@main
enum CareLinkChecks {
    static func main() throws {
        let now = Date(timeIntervalSince1970: 1_700_000_600)
        let measuredAt = Date(timeIntervalSince1970: 1_700_000_000)
        let synthetic = """
        {"lastSG":{"sg":126,"datetime":"2023-11-15T01:13:20+0300"},
         "lastSGTrend":"DOWN","bgUnits":"mg/dL"}
        """
        func decode(_ json: String, zone: TimeZone? = nil, at date: Date = now) throws -> GlucoseReading {
            try CareLinkReadingDecoder.decode(Data(json.utf8), pumpTimeZone: zone, now: date)
        }
        let expected = GlucoseReading(valueMgDl: 126, trend: .falling, measuredAt: measuredAt)
        let direct = try decode(synthetic)
        precondition(direct == expected)
        let wrapped = try decode("{\"patientData\":" + synthetic + "}")
        precondition(wrapped == expected)

        let local = synthetic.replacingOccurrences(of: "+0300", with: "")
        let localized = try decode(local, zone: TimeZone(identifier: "Europe/Istanbul"))
        precondition(localized == expected)
        do {
            _ = try decode(local)
            preconditionFailure("Offsetless sample accepted without a pump time zone")
        } catch CareLinkError.invalidReading {}
        do {
            _ = try decode(synthetic.replacingOccurrences(of: "mg/dL", with: "mmol/L"))
            preconditionFailure("Unverified unit accepted")
        } catch CareLinkError.unverifiedUnit {}
        do {
            _ = try decode(synthetic, at: measuredAt.addingTimeInterval(-61))
            preconditionFailure("Future sample accepted")
        } catch CareLinkError.invalidReading {}

        let payload = GlucosePayload(reading: direct, receivedAt: now, isDemo: false)
        precondition(!payload.isDemo && !direct.isStale(at: now))
        precondition(direct.isStale(at: direct.staleAt))
        precondition(payload.timelineDates(from: now) == [now, direct.staleAt])
        precondition(!payload.supersedes(payload))
        let snapshot = GlucoseSnapshot(sentAt: now, payload: nil)
        let decoded = try JSONDecoder().decode(GlucoseSnapshot.self, from: JSONEncoder().encode(snapshot))
        precondition(decoded == snapshot && decoded.isValid(at: now))
        precondition(!decoded.isValid(at: now.addingTimeInterval(-61)))
        print("CareLink synthetic checks passed")
    }
}
