import Foundation
import AuthenticationServices

/// Authentication design placeholder, NOT a working CareLink login.
/// The third-party Python project uses interactive browser login and CAPTCHA.
/// We must verify the authorized callback and token flow before implementing
/// ASWebAuthenticationSession; do not ask users to enter passwords into our UI.
@MainActor
final class CareLinkAuthCoordinator: ObservableObject {
    @Published private(set) var state: CareLinkConnectionState = .notConnected

    func explainConnection() -> String {
        "CareLink bağlantısı henüz hazır değil. Giriş bilgilerinizi bu uygulamaya yazmayın."
    }
}
