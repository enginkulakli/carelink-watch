import Combine
import EventKit
import Foundation

@MainActor
final class CalendarTestStore: ObservableObject {
    private static let calendarTitle = "CareLink Test"
    private static let selectionKey = "calendarTest.selectedCalendar"
    private static let marker = URL(string: "carelink-calendar-poc://test-reading/v1")!

    private let events = EKEventStore()
    private let defaults = UserDefaults.standard
    @Published private(set) var choices: [EKCalendar] = []
    @Published private(set) var selected: EKCalendar?
    @Published private(set) var hasAccess = false
    @Published private(set) var needsSettings = false
    @Published private(set) var isRequesting = false
    @Published private(set) var message: String?

    func reload() {
        let status = EKEventStore.authorizationStatus(for: .event)
        hasAccess = status == .fullAccess
        needsSettings = status == .denied || status == .restricted || status == .writeOnly
        choices = hasAccess ? events.calendars(for: .event).filter {
            $0.allowsContentModifications && $0.title == Self.calendarTitle && $0.source.sourceType == .calDAV
        } : []
        let identifier = defaults.string(forKey: Self.selectionKey)
        selected = choices.first { $0.calendarIdentifier == identifier }
    }

    func requestAccess() async {
        guard !isRequesting, EKEventStore.authorizationStatus(for: .event) == .notDetermined else {
            reload()
            return
        }
        isRequesting = true
        defer {
            isRequesting = false
            reload()
        }
        do {
            let granted = try await events.requestFullAccessToEvents()
            message = granted ? "Test takvimini seçin." : "Tam takvim erişimi verilmedi."
        } catch {
            message = "Takvim izni istenemedi. Yeniden deneyin."
        }
    }

    func select(_ calendar: EKCalendar) {
        defaults.set(calendar.calendarIdentifier, forKey: Self.selectionKey)
        reload()
        message = selected == nil ? "Test takvimi artık kullanılamıyor." : nil
    }

    func write(_ reading: GlucoseReading) {
        guard let calendar = writableSelection() else { return }
        let now = Date()
        guard let snapshot = CalendarTestSnapshot(reading: reading, now: now) else {
            message = "Ölçüm saati ileride görünüyor. Pompa saatini kontrol edin."
            return
        }
        let existing = testEvents(in: calendar, now: now)
        let event = existing.first ?? EKEvent(eventStore: events)
        event.calendar = calendar
        event.title = snapshot.title
        event.notes = "CareLink test ölçümü: \(reading.valueMgDl) mg/dL\nÖlçüm zamanı: \(reading.measuredAt.formatted())"
        event.url = Self.marker
        event.startDate = snapshot.start
        event.endDate = snapshot.end
        event.alarms = nil
        do {
            try events.save(event, span: .thisEvent, commit: false)
            for duplicate in existing.dropFirst() {
                try events.remove(duplicate, span: .thisEvent, commit: false)
            }
            try events.commit()
            defaults.set(event.eventIdentifier, forKey: eventKey(for: calendar))
            message = "Etkinlik iPhone’a yazıldı. Takvim’de ve Watch kadranında kontrol edin."
        } catch {
            events.reset()
            message = "Test etkinliği yazılamadı. Takvim erişimini kontrol edip yeniden deneyin."
        }
    }

    func cleanUp() {
        guard let calendar = writableSelection() else { return }
        do {
            for event in testEvents(in: calendar, now: .now) {
                try events.remove(event, span: .thisEvent, commit: false)
            }
            try events.commit()
            defaults.removeObject(forKey: eventKey(for: calendar))
            message = "Test takviminde uygulamanın etkinliği kalmadı."
        } catch {
            events.reset()
            message = "Test etkinliği silinemedi. Yeniden deneyin."
        }
    }

    private func writableSelection() -> EKCalendar? {
        reload()
        if selected == nil {
            message = hasAccess ? "Yazılabilir test takvimini yeniden seçin." : "Tam takvim erişimi gerekli."
        }
        return selected
    }

    private func eventKey(for calendar: EKCalendar) -> String {
        "calendarTest.event.\(calendar.calendarIdentifier)"
    }

    private func testEvents(in calendar: EKCalendar, now: Date) -> [EKEvent] {
        let predicate = events.predicateForEvents(
            withStart: now.addingTimeInterval(-30 * 24 * 60 * 60),
            end: now.addingTimeInterval(24 * 60 * 60),
            calendars: [calendar]
        )
        var matches = events.events(matching: predicate).filter { $0.url == Self.marker }
        if let identifier = defaults.string(forKey: eventKey(for: calendar)),
           let event = events.event(withIdentifier: identifier),
           event.calendar.calendarIdentifier == calendar.calendarIdentifier,
           event.url == Self.marker,
           !matches.contains(where: { $0.eventIdentifier == identifier }) {
            matches.append(event)
        }
        return matches
    }
}
