import Foundation

@MainActor
final class CareLinkAuthCoordinator {
    private let client = CareLinkClient()
    private let vault = CareLinkSessionStore()

    func hasSession() throws -> Bool { try vault.load() != nil }

    func importSession(_ url: URL) throws {
        let accessible = url.startAccessingSecurityScopedResource()
        defer { if accessible { url.stopAccessingSecurityScopedResource() } }
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        guard let data = try file.read(upToCount: 65_537), data.count <= 65_536,
              let session = try? JSONDecoder().decode(CareLinkSession.self, from: data), session.isValid else {
            throw CareLinkError.invalidSession
        }
        try vault.save(JSONEncoder().encode(session))
    }

    func disconnect() throws { try vault.clear() }

    func fetch(pumpTimeZone: TimeZone?) async throws -> GlucoseReading {
        guard let data = try vault.load() else { throw CareLinkError.expired }
        let session = try JSONDecoder().decode(CareLinkSession.self, from: data)
        guard session.isValid else { throw CareLinkError.invalidSession }
        do {
            return try await client.fetch(session, pumpTimeZone: pumpTimeZone)
        } catch CareLinkError.expired {
            try Task.checkCancellation()
            let refreshed = try await client.renew(session)
            // A rotated refresh token must be saved before attempting the next data request.
            try vault.save(JSONEncoder().encode(refreshed))
            try Task.checkCancellation()
            return try await client.fetch(refreshed, pumpTimeZone: pumpTimeZone)
        }
    }
}
