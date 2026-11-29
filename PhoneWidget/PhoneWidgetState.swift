import Foundation

enum PhoneWidgetState: Codable, Equatable {
    case noData
    case reading(GlucosePayload)
    case fetchError
    case sharingUnavailable

    var payload: GlucosePayload? {
        guard case let .reading(payload) = self else { return nil }
        return payload
    }

    var status: String {
        switch self {
        case .noData: return "Veri yok"
        case .fetchError: return "CareLink hatası"
        case .sharingUnavailable: return "Paylaşım yok"
        case .reading: return ""
        }
    }
}
