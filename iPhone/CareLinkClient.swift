import Foundation

enum CareLinkError: Error {
    case expired, unavailable, followerRequired, patientSelection, invalidSession
    case unverifiedUnit, invalidReading

    var message: String {
        switch self {
        case .expired: return "Oturum sona erdi. Mac’te yeniden giriş yapıp oturumu aktarın."
        case .unavailable: return "CareLink’e şu anda ulaşılamıyor."
        case .followerRequired: return "Bir Care Partner takipçi oturumu gerekli."
        case .patientSelection: return "Bu sürüm tam bir bağlı hasta gerektirir."
        case .invalidSession: return "Oturum dosyası geçersiz veya okunamadı."
        case .unverifiedUnit: return "CareLink ölçüm birimi doğrulanamadı."
        case .invalidReading: return "Sensör değeri veya ölçüm zamanı doğrulanamadı."
        }
    }
}

struct CareLinkSession: Codable {
    var access_token: String
    var refresh_token: String
    let client_id: String
    let client_secret: String?
    let mag_identifier: String?

    enum CodingKeys: String, CodingKey {
        case access_token, refresh_token, client_id, client_secret
        case mag_identifier = "mag-identifier"
    }

    var isValid: Bool {
        [access_token, refresh_token, client_id].allSatisfy { !$0.isEmpty }
            && [access_token, mag_identifier ?? ""].allSatisfy {
                $0.utf8.allSatisfy { (33...126).contains($0) }
            }
    }
}

final class CareLinkClient: NSObject, URLSessionTaskDelegate {
    private let api = "https://carelink.minimed.eu/api/carepartner/v2"
    private let display = "https://clcloud.minimed.eu/connect/carepartner/v13/display/message"
    private let configuration = "https://carelink.minimed.eu/configs/v1/carepartner_auth0_ous_sso_config_v1.json"

    private func request(
        _ address: String, credentials: CareLinkSession? = nil,
        body: Data? = nil, contentType: String = "application/json", refreshing: Bool = false
    ) async throws -> Data {
        guard let url = URL(string: address), url.scheme == "https" else { throw CareLinkError.unavailable }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let credentials, !refreshing {
            request.setValue("Bearer " + credentials.access_token, forHTTPHeaderField: "Authorization")
        }
        request.setValue(credentials?.mag_identifier, forHTTPHeaderField: "mag-identifier")
        if let body {
            request.httpMethod = "POST"
            request.httpBody = body
            request.setValue(contentType, forHTTPHeaderField: "Content-Type")
        }

        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.timeoutIntervalForResource = 25
        let session = URLSession(configuration: config, delegate: self, delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }
        let (data, response) = try await session.data(for: request)
        guard let status = (response as? HTTPURLResponse)?.statusCode else { throw CareLinkError.unavailable }
        if status == 401 || status == 403 || (refreshing && status == 400) { throw CareLinkError.expired }
        guard status == 200 else { throw CareLinkError.unavailable }
        return data
    }

    func urlSession(
        _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }

    private struct User: Decodable { let username: String?; let role: String }
    private struct AccessClaims: Decodable {
        struct Details: Decodable { let preferred_username: String }
        let token_details: Details
    }

    // The EU follower response can omit the username. The token claim is only
    // a request parameter; the CareLink server validates the token and role.
    private func usernameClaim(_ token: String) -> String? {
        let parts = token.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3 else { return nil }
        var body = parts[1].replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        body += String(repeating: "=", count: (4 - body.count % 4) % 4)
        guard let data = Data(base64Encoded: body),
              let claims = try? JSONDecoder().decode(AccessClaims.self, from: data) else { return nil }
        return claims.token_details.preferred_username
    }
    private struct Patient: Decodable { let username: String }

    func fetch(_ session: CareLinkSession, pumpTimeZone: TimeZone?) async throws -> GlucoseReading {
        let decoder = JSONDecoder()
        let user = try decoder.decode(User.self, from: await request(api + "/users/me", credentials: session))
        guard ["CARE_PARTNER", "CARE_PARTNER_OUS"].contains(user.role) else {
            throw CareLinkError.followerRequired
        }
        guard let username = user.username ?? usernameClaim(session.access_token), !username.isEmpty else {
            throw CareLinkError.invalidSession
        }
        let patients = try decoder.decode([Patient].self, from: await request(api + "/links/patients", credentials: session))
        guard patients.count == 1, let patient = patients.first, !patient.username.isEmpty else {
            throw CareLinkError.patientSelection
        }
        let body = try JSONEncoder().encode(["username": username, "role": "carepartner", "patientId": patient.username])
        let data = try await request(display, credentials: session, body: body)
        return try CareLinkReadingDecoder.decode(data, pumpTimeZone: pumpTimeZone)
    }

    private struct SSO: Decodable {
        struct Server: Decodable { let hostname: String; let port: Int; let prefix: String }
        struct Endpoints: Decodable { let token_endpoint_path: String }
        struct Client: Decodable { let client_id: String }
        let server: Server
        let system_endpoints: Endpoints
        let client: Client
    }
    private struct Refreshed: Decodable { let access_token: String; let refresh_token: String? }

    func renew(_ session: CareLinkSession) async throws -> CareLinkSession {
        let decoder = JSONDecoder()
        let config = try decoder.decode(SSO.self, from: await request(configuration))
        // This HTTPS configuration is served by the fixed EU CareLink origin.
        // Construct the delegated authority from components and refuse redirects.
        let host = config.server.hostname
        guard config.client.client_id == session.client_id, config.server.port == 443,
              host.contains("."), host.utf8.allSatisfy({
                  (48...57).contains($0) || (65...90).contains($0) || (97...122).contains($0) || $0 == 45 || $0 == 46
              }) else { throw CareLinkError.invalidSession }
        var url = URLComponents()
        url.scheme = "https"
        url.host = host
        let prefix = config.server.prefix.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let tokenPath = config.system_endpoints.token_endpoint_path
        guard tokenPath.hasPrefix("/") else { throw CareLinkError.unavailable }
        url.path = (prefix.isEmpty ? "" : "/" + prefix) + tokenPath
        guard let address = url.url?.absoluteString else { throw CareLinkError.unavailable }
        var fields = ["grant_type": "refresh_token", "client_id": session.client_id, "refresh_token": session.refresh_token]
        fields["client_secret"] = session.client_secret
        let allowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        let body = try fields.map { key, value in
            guard let encoded = value.addingPercentEncoding(withAllowedCharacters: allowed) else {
                throw CareLinkError.invalidSession
            }
            return key + "=" + encoded
        }.joined(separator: "&")
        let data = try await request(address, credentials: session, body: Data(body.utf8),
                                     contentType: "application/x-www-form-urlencoded", refreshing: true)
        let tokens = try decoder.decode(Refreshed.self, from: data)
        var updated = session
        updated.access_token = tokens.access_token
        updated.refresh_token = tokens.refresh_token ?? session.refresh_token
        guard updated.isValid else { throw CareLinkError.invalidSession }
        return updated
    }
}
