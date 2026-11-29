import Foundation

struct WatchDiagnostics: Codable {
    enum Event: String, Codable {
        case cachedContext = "Oturum açılışında önbellek"
        case applicationContext = "Uygulama bağlamı"
        case userInfo = "Arka plan kullanıcı bilgisi"
        case message = "Anlık mesaj"
    }

    enum Outcome: String, Codable {
        case accepted = "Snapshot kabul edildi"
        case noContext = "Önbellekte bağlam yok"
        case invalid = "Paket okunamadı veya geçersiz"
        case duplicate = "Tekrar veya daha eski snapshot"
        case saveFailed = "Snapshot kaydedilemedi"
    }

    var event: Event?
    var eventAt: Date?
    var outcome: Outcome?
    var activationFailed = false
    var receivedAt: Date?
    var backgroundReceipt: Date?
    var backgroundMeasurement: Date?
    var deliveryMethod: Event?
    var reloadRequestedAt: Date?

    private static let key = "watchDeliveryDiagnostics"

    static func load() -> Self {
        guard let data = UserDefaults.standard.data(forKey: key),
              let diagnostics = try? PropertyListDecoder().decode(Self.self, from: data) else {
            return Self()
        }
        return diagnostics
    }

    func save() {
        if let data = try? PropertyListEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Self.key)
        }
    }
}
