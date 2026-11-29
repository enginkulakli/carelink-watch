import Foundation

enum PhoneWidgetStorage {
    static let kind = "CareLinkPhoneGlucose"
    private static let group = "group.com.enginkulakli.carelinkwatch"

    private static var directory: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?
            .appendingPathComponent("PhoneGlucoseWidget", isDirectory: true)
    }

    static func load() -> PhoneWidgetState {
        guard let directory else { return .sharingUnavailable }
        do {
            let data = try Data(contentsOf: directory.appendingPathComponent("state.json"))
            let state = try JSONDecoder().decode(PhoneWidgetState.self, from: data)
            guard state.payload?.isValid() ?? true else { return .fetchError }
            return state
        } catch let error as NSError where error.domain == NSCocoaErrorDomain
            && error.code == NSFileReadNoSuchFileError {
            return .noData
        } catch {
            return .fetchError
        }
    }

    // A single atomic file keeps the reading and its display state consistent across processes.
    static func save(_ state: PhoneWidgetState) -> Bool {
        guard var directory, load() != state else { return false }
        let file = directory.appendingPathComponent("state.json")
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            var resources = URLResourceValues()
            resources.isExcludedFromBackup = true
            try directory.setResourceValues(resources)
            let data = try JSONEncoder().encode(state)
            try data.write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            return true
        } catch {
            // Remove the previous reading if a state change cannot be persisted.
            do {
                try FileManager.default.removeItem(at: file)
                return true
            } catch {
                return false
            }
        }
    }
}
