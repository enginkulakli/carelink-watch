import Foundation

@main
enum CareLinkChecks {
    private static func require<T>(_ value: T?) throws -> T {
        guard let value else { throw CareLinkError.invalidReading }
        return value
    }

    static func main() throws {
        let now = Date(timeIntervalSince1970: 1_700_000_600)
        let measuredAt = Date(timeIntervalSince1970: 1_700_000_000)
        let synthetic = """
        {"lastSG":{"sg":126,"datetime":"2023-11-15T01:13:20+0300"},
         "lastSGTrend":"DOWN","bgUnits":"mg/dL"}
        """
        func decode(
            _ json: String, zone: TimeZone? = nil, at date: Date = now,
            source: String = CareLinkReadingDecoder.euCarePartnerV13
        ) throws -> GlucoseReading {
            try CareLinkReadingDecoder.decode(Data(json.utf8), source: source, pumpTimeZone: zone, now: date)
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
        let withoutDisplayUnit = """
        {"lastSG":{"sg":126,"timestamp":"2023-11-14T22:13:20Z"},"lastSGTrend":"DOWN"}
        """
        let withoutUnit = try decode(withoutDisplayUnit)
        precondition(withoutUnit == expected)

        let mmolDisplay = try decode(
            "{\"patientData\":" + synthetic.replacingOccurrences(of: "mg/dL", with: "MMOL_L") + "}"
        )
        precondition(mmolDisplay == expected)

        do {
            _ = try decode(synthetic, source: "https://clcloud.minimed.eu/connect/carepartner/v14/display/message")
            preconditionFailure("Unverified endpoint accepted")
        } catch CareLinkError.unverifiedUnit {}
        for value in ["7.0", "7.2", "401"] {
            do {
                _ = try decode(synthetic.replacingOccurrences(of: "126", with: value))
                preconditionFailure("Invalid raw SG accepted")
            } catch CareLinkError.invalidReading {}
        }
        do {
            _ = try decode(synthetic, at: measuredAt.addingTimeInterval(-61))
            preconditionFailure("Future sample accepted")
        } catch CareLinkError.invalidReading {}

        let payload = GlucosePayload(reading: direct, receivedAt: now, isDemo: false)
        precondition(!payload.isDemo && !direct.isStale(at: now))
        precondition(direct.isStale(at: direct.staleAt))
        precondition(payload.timelineDates(from: now) == [now, direct.staleAt])
        precondition(!payload.supersedes(payload))
        let calendar = try require(CalendarTestSnapshot(reading: direct, now: now))
        precondition(calendar.title.hasPrefix("126 ↘"))
        precondition(calendar.start == now.addingTimeInterval(30))
        precondition(calendar.end == direct.staleAt)
        let nearExpiry = direct.staleAt.addingTimeInterval(-20)
        let staleCalendar = try require(CalendarTestSnapshot(reading: direct, now: nearExpiry))
        precondition(staleCalendar.title.hasPrefix("ESKİ 126 ↘"))
        precondition(staleCalendar.end.timeIntervalSince(staleCalendar.start) == 600)
        precondition(CalendarTestSnapshot(reading: direct, now: measuredAt.addingTimeInterval(-61)) == nil)

        let upcoming = try require(CalendarTestSnapshot(reading: direct, now: now, timing: .upcoming))
        precondition(upcoming.start == now.addingTimeInterval(300))
        precondition(upcoming.end == now.addingTimeInterval(2100))
        precondition(upcoming.title.hasPrefix("TEST · "))
        let inProgress = try require(CalendarTestSnapshot(reading: direct, now: direct.staleAt, timing: .inProgress))
        precondition(inProgress.start == direct.staleAt.addingTimeInterval(-60))
        precondition(inProgress.end == direct.staleAt.addingTimeInterval(1740))
        precondition(inProgress.title.hasPrefix("TEST · ESKİ "))
        let cutoff = try require(CalendarTestSnapshot(reading: direct, now: direct.staleAt.addingTimeInterval(-30)))
        precondition(cutoff.end > cutoff.start)

        let later = GlucoseReading(valueMgDl: 130, trend: .stable, measuredAt: measuredAt.addingTimeInterval(300))
        let laterPayload = GlucosePayload(reading: later, isDemo: false)
        precondition(CalendarTestSnapshot.automaticReading(incoming: later, current: laterPayload) == later)
        precondition(CalendarTestSnapshot.automaticReading(incoming: later, current: nil) == later)
        precondition(CalendarTestSnapshot.automaticReading(incoming: direct, current: laterPayload) == nil)
        precondition(CalendarTestSnapshot.automaticReading(incoming: direct, current: GlucosePayload(reading: direct)) == nil)
        let sameTimestamp = GlucoseReading(valueMgDl: 131, trend: .stable, measuredAt: later.measuredAt)
        precondition(CalendarTestSnapshot.automaticReading(incoming: sameTimestamp, current: laterPayload) == later)
        typealias Decision = CalendarTestSnapshot.WriteDecision
        precondition(Decision(reading: later, latest: nil, eventCount: 0, manual: false) == .save)
        precondition(Decision(reading: later, latest: direct.measuredAt, eventCount: 1, manual: false) == .save)
        precondition(Decision(reading: direct, latest: later.measuredAt, eventCount: 1, manual: false) == .older)
        precondition(Decision(reading: later, latest: later.measuredAt, eventCount: 1, manual: false) == .alreadyRecorded)
        precondition(Decision(reading: later, latest: later.measuredAt, eventCount: 1, manual: true) == .save)
        precondition(Decision(reading: later, latest: later.measuredAt, eventCount: 2, manual: false) == .save)

        let snapshot = GlucoseSnapshot(sentAt: now, payload: nil)
        let decoded = try JSONDecoder().decode(GlucoseSnapshot.self, from: JSONEncoder().encode(snapshot))
        precondition(decoded == snapshot && decoded.isValid(at: now))
        precondition(!decoded.isValid(at: now.addingTimeInterval(-61)))
        let demo = GlucosePayload(reading: DemoGlucose.reading(mode: .fixed, at: now), receivedAt: now)
        let widgetStates: [PhoneWidgetState] = [
            .noData, .sharingUnavailable, .fetchError, .reading(payload), .reading(demo)
        ]
        for state in widgetStates {
            let data = try JSONEncoder().encode(state)
            let restored = try JSONDecoder().decode(PhoneWidgetState.self, from: data)
            precondition(restored == state)
        }
        precondition(PhoneWidgetState.fetchError.payload == nil)
        precondition(PhoneWidgetState.reading(demo).payload?.isDemo == true)
        precondition(payload.timelineDates(from: direct.staleAt) == [direct.staleAt])
        print("CareLink synthetic checks passed")
    }
}
