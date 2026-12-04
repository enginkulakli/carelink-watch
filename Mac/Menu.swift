import SwiftUI
import AppKit
import UniformTypeIdentifiers
import AuthenticationServices
import CryptoKit

@MainActor
final class Monitor: NSObject, ObservableObject {
    @Published var now = Date()
    @Published var reading: GlucoseReading?
    @Published var status = "CareLink oturumu gerekli"
    @Published var busy = false
    @Published private(set) var lastAttempt: Date?
    @Published private(set) var lastSuccess: Date?
    @Published private(set) var trigger = ""
    @Published private(set) var next = Date.distantPast
    @Published private(set) var synchronized = false
    private var retries = 0
    private var estimatedInterval: TimeInterval = 300

    private var uploadGrace: TimeInterval {
        let value = UserDefaults.standard.object(forKey: "UploadGraceSeconds") as? NSNumber
        return min(60, max(0, value?.doubleValue ?? 10))
    }

    private func plan(for measured: Date, previous: Date?, at now: Date) {
        if previous.map({ measured > $0 }) ?? true {
            retries = 0
            let gap = previous.map { measured.timeIntervalSince($0) } ?? 300
            // Only adjacent, near-five-minute samples inform the estimate.
            estimatedInterval = (270...330).contains(gap) ? gap : 300
        }
        let anchor = max(measured, previous ?? measured)
        let expected = anchor.addingTimeInterval(estimatedInterval + uploadGrace)
        synchronized = true
        if expected > now {
            next = expected
        } else if now.timeIntervalSince(expected) < 120 && retries < 2 {
            retries += 1
            next = now.addingTimeInterval(retries == 1 ? 25 : 50)
        } else {
            synchronized = false
            next = now.addingTimeInterval(300)
        }
    }

    private var lastStart = Date.distantPast
    private var delay: TimeInterval = 60
    @Published private(set) var needsLogin = false
    private let login = CareLinkBrowserLogin()
    private let auth = CareLinkAuthCoordinator()

    override init() {
        super.init()
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(wake),
            name: NSWorkspace.didWakeNotification, object: nil)
        let timer = Timer(timeInterval: 5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        refresh(source: "Başlangıç")
    }

    @objc private func wake() {
        now = Date()
        if now >= next { refresh(source: "Uyanma") }
    }

    private func tick() {
        now = Date()
        if now >= next { refresh(source: "Otomatik") }
    }

    var label: String {
        GlucoseReading.label(reading)
    }

    func refresh(source: String = "Manuel") {
        guard !busy, Date().timeIntervalSince(lastStart) >= 10 else { return }
        lastStart = Date()
        busy = true
        Task {
            defer { busy = false }
            do {
                guard try auth.hasSession() else {
                    status = "CareLink oturumu gerekli"
                    next = .distantFuture
                    return
                }
                lastAttempt = Date()
                trigger = source
                status = "Sorgulanıyor…"
                let result = try await auth.fetch(pumpTimeZone: TimeZone(identifier: "Europe/Istanbul"))
                let previous = reading?.measuredAt
                if result.measuredAt >= (previous ?? .distantPast) { reading = result }
                now = Date()
                lastSuccess = now
                status = previous.map { result.measuredAt <= $0 } == true ? "Bağlı · yeni ölçüm yok" : "Bağlı"
                needsLogin = false
                delay = 60
                plan(for: result.measuredAt, previous: previous, at: now)
            } catch {
                synchronized = false
                reading = GlucoseReading.afterFailure(error, previous: reading)
                status = (error as? CareLinkError)?.message ?? "Bağlantı veya Anahtar Zinciri hatası"
                if let issue = error as? CareLinkError, [.expired, .invalidSession].contains(issue) {
                    needsLogin = true
                    status = "CareLink oturumu yenilenemedi · yeniden giriş yapın"
                    next = .distantFuture
                } else if let issue = error as? CareLinkError, [.invalidReading, .unverifiedUnit].contains(issue) {
                    next = Date().addingTimeInterval(300)
                    delay = 60
                } else {
                    status += " · \(Int(delay / 60)) dk sonra tekrar"
                    next = Date().addingTimeInterval(delay)
                    delay = min(delay * 2, 900)
                }
            }
        }
    }

    func signIn() {
        guard !busy else { return }
        busy = true
        let before = status
        status = "CareLink girişi bekleniyor…"
        Task {
            do {
                try await login.signIn()
                busy = false
                startNewSession()
            } catch {
                busy = false
                if (error as? ASWebAuthenticationSessionError)?.code == .canceledLogin {
                    status = before
                } else {
                    status = "CareLink girişi tamamlanamadı · tekrar deneyin"
                }
            }
        }
    }

    private func startNewSession() {
        reading = nil
        lastAttempt = nil
        lastSuccess = nil
        synchronized = false
        needsLogin = false
        delay = 60
        lastStart = .distantPast
        refresh(source: "Giriş")
    }

    func pickSession() {
        guard !busy else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        NSApp.activate(ignoringOtherApps: true)
        busy = true
        let result = panel.runModal()
        busy = false
        guard result == .OK, let url = panel.url else { return }
        do {
            try auth.importSession(url)
            startNewSession()
        } catch { status = "Dosya okunamadı veya oturum kaydedilemedi" }
    }
}

@main
struct CareLinkMenu: App {
    @StateObject private var monitor = Monitor()
    var body: some Scene {
        MenuBarExtra {
            if let r = monitor.reading {
                Text("\(r.valueMgDl) mg/dL  \(r.arrows)")
                Text("Ölçüm: \(r.time)")
                Text("Sensör ölçümü: \(max(0, Int(monitor.now.timeIntervalSince(r.measuredAt) / 60))) dakika önce")
                if r.isStale(at: monitor.now) { Text("Ölçüm güncel değil") }
            }
            Text(monitor.status)
            Divider()
            Menu("Sorgu bilgileri") {
                Text(monitor.synchronized ? "Sensöre senkronize" : "Standart aralık")
                if let reading = monitor.reading {
                    Text("Son sensör ölçümü: \(reading.time)")
                } else { Text("Son sensör ölçümü: Veri yok") }
                if let attempt = monitor.lastAttempt {
                    Text("Son deneme (\(monitor.trigger)): \(attempt.formatted(date: .abbreviated, time: .standard))")
                } else { Text("Henüz sorgu yapılmadı") }
                if let success = monitor.lastSuccess {
                    Text("Son başarılı sorgu: \(success.formatted(date: .abbreviated, time: .standard))")
                } else { Text("Henüz başarılı sorgu yok") }
                if monitor.busy { Text("İşlem sürüyor") }
                else if monitor.next == .distantFuture { Text("Otomatik sorgu için oturum gerekli") }
                else { Text("Planlanan sorgu: \(monitor.next.formatted(date: .abbreviated, time: .standard))") }
            }
            Button("Şimdi yenile") { monitor.refresh() }.disabled(monitor.busy)
            Button(monitor.needsLogin ? "Yeniden Giriş Yap" : "CareLink’e Giriş Yap") { monitor.signIn() }
                .disabled(monitor.busy)
            Menu("Diğer giriş seçenekleri") {
                Button("Mevcut oturumu içe aktar…") { monitor.pickSession() }.disabled(monitor.busy)
            }
            Text("Yardımcı gösterge · Alarmlar için pompayı kullanın")
            Button("Çık") { NSApp.terminate(nil) }
        } label: { Text(monitor.label) }
    }
}

@MainActor
private final class CareLinkBrowserLogin: NSObject, ASWebAuthenticationPresentationContextProviding, URLSessionTaskDelegate {
    enum LoginError: Error { case configuration, callback, response }

    struct Configuration: Decodable {
        struct Server: Decodable { let hostname: String; let port: Int; let prefix: String }
        struct Client: Decodable { let client_id: String; let redirect_uri: String; let scope: String; let audience: String }
        struct Endpoints: Decodable { let authorization_endpoint_path: String; let token_endpoint_path: String }
        let server: Server
        let client: Client
        let system_endpoints: Endpoints

        func endpoint(_ path: String) throws -> URLComponents {
            guard server.port == 443, server.hostname.contains("."),
                  server.hostname.range(of: #"^[A-Za-z0-9.-]+$"#, options: .regularExpression) != nil,
                  path.hasPrefix("/") else { throw LoginError.configuration }
            var result = URLComponents()
            result.scheme = "https"
            result.host = server.hostname
            let prefix = server.prefix.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            result.path = (prefix.isEmpty ? "" : "/" + prefix) + path
            return result
        }
    }

    struct Tokens: Decodable { let access_token: String; let refresh_token: String }
    private let window = ASPresentationAnchor()
    private var browser: ASWebAuthenticationSession?

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor { window }

    nonisolated func urlSession(
        _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void
    ) { completionHandler(nil) }

    private func load(_ request: URLRequest) async throws -> Data {
        let settings = URLSessionConfiguration.ephemeral
        settings.httpShouldSetCookies = false
        settings.timeoutIntervalForResource = 25
        let client = URLSession(configuration: settings, delegate: self, delegateQueue: nil)
        defer { client.finishTasksAndInvalidate() }
        let (data, response) = try await client.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw LoginError.response }
        return data
    }

    private func base64URL<D: DataProtocol>(_ bytes: D) -> String {
        Data(bytes).base64EncodedString().replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
    }

    func signIn() async throws {
        let address = URL(string: "https://carelink.minimed.eu/configs/v1/carepartner_auth0_ous_sso_config_v1.json")!
        let config = try JSONDecoder().decode(Configuration.self, from: await load(URLRequest(url: address)))
        guard let redirect = URLComponents(string: config.client.redirect_uri),
              let scheme = redirect.scheme, scheme != "http", scheme != "file",
              redirect.query == nil, redirect.fragment == nil,
              redirect.user == nil, redirect.password == nil else { throw LoginError.configuration }
        let state = UUID().uuidString
        let verifier = base64URL(Data((UUID().uuidString + UUID().uuidString).utf8))
        let challenge = base64URL(SHA256.hash(data: Data(verifier.utf8)).withUnsafeBytes { Data($0) })
        var authorize = try config.endpoint(config.system_endpoints.authorization_endpoint_path)
        authorize.queryItems = [
            .init(name: "client_id", value: config.client.client_id),
            .init(name: "redirect_uri", value: config.client.redirect_uri),
            .init(name: "scope", value: config.client.scope),
            .init(name: "audience", value: config.client.audience),
            .init(name: "response_type", value: "code"),
            .init(name: "state", value: state),
            .init(name: "code_challenge_method", value: "S256"),
            .init(name: "code_challenge", value: challenge)
        ]
        guard let loginURL = authorize.url,
              let tokenURL = try config.endpoint(config.system_endpoints.token_endpoint_path).url
        else { throw LoginError.configuration }

        let result = try await open(loginURL, redirect: redirect, scheme: scheme)
        guard var callback = URLComponents(url: result, resolvingAgainstBaseURL: false)
        else { throw LoginError.callback }
        let items = callback.queryItems ?? []
        callback.query = nil
        let states = items.filter { $0.name == "state" }
        let codes = items.filter { $0.name == "code" }
        guard callback == redirect, !items.contains(where: { $0.name == "error" }),
              states.count == 1, states.first?.value == state,
              codes.count == 1, let code = codes.first?.value, !code.isEmpty else { throw LoginError.callback }

        var request = URLRequest(url: tokenURL)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let fields = ["grant_type": "authorization_code", "client_id": config.client.client_id,
                      "redirect_uri": config.client.redirect_uri, "code": code, "code_verifier": verifier]
        let allowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        let body = try fields.map { key, value in
            guard let encoded = value.addingPercentEncoding(withAllowedCharacters: allowed)
            else { throw LoginError.response }
            return key + "=" + encoded
        }.joined(separator: "&")
        request.httpBody = Data(body.utf8)
        let token = try JSONDecoder().decode(Tokens.self, from: await load(request))
        let credentials = CareLinkSession(access_token: token.access_token, refresh_token: token.refresh_token,
            client_id: config.client.client_id, client_secret: nil, mag_identifier: nil)
        guard credentials.isValid else { throw LoginError.response }
        try CareLinkSessionStore().save(JSONEncoder().encode(credentials))
    }

    private func open(_ url: URL, redirect: URLComponents, scheme: String) async throws -> URL {
        defer { browser = nil }
        return try await withCheckedThrowingContinuation { continuation in
            let completion: (URL?, Error?) -> Void = { result, error in
                if let result { continuation.resume(returning: result) }
                else { continuation.resume(throwing: error ?? LoginError.callback) }
            }
            let session: ASWebAuthenticationSession
            if scheme == "https" {
                guard #available(macOS 14.4, *), let host = redirect.host else {
                    continuation.resume(throwing: LoginError.configuration)
                    return
                }
                session = ASWebAuthenticationSession(url: url,
                    callback: .https(host: host, path: redirect.path), completionHandler: completion)
            } else {
                session = ASWebAuthenticationSession(url: url, callbackURLScheme: scheme, completionHandler: completion)
            }
            session.presentationContextProvider = self
            browser = session
            if !session.start() { continuation.resume(throwing: LoginError.callback) }
        }
    }
}
