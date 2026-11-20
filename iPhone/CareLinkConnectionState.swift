import Foundation

enum CareLinkConnectionState: Equatable {
    case notConnected
    case connecting
    case connected
    case expired
    case failed(String)
}

// Authentication is deliberately NOT implemented yet.
// The reference Python client uses an interactive browser login with CAPTCHA.
// Never collect passwords in a custom Swift form or commit tokens to GitHub.
// A future implementation must verify the Care Partner login flow and use
// system browser authentication and Keychain for sensitive session material.
