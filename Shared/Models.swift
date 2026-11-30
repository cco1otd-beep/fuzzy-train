import Foundation

enum Verdict: String, Codable {
    case aceita = "ACEITA"
    case talvez = "TALVEZ"
    case naoPega = "NÃO PEGA"

    var emoji: String {
        switch self {
        case .aceita: return "🟢"
        case .talvez: return "🟡"
        case .naoPega: return "🔴"
        }
    }
}

struct Offer: Codable, Identifiable, Equatable {
    var id: UUID
    var date: Date
    var platform: String
    var category: String
    var price: Double
    var pickupMin: Double
    var pickupKm: Double
    var tripMin: Double
    var tripKm: Double
    var rating: Double?
    var ratingCount: Int?
    var perKm: Double
    var perHour: Double
    var netPerKm: Double
    var netPerHour: Double
    var verdict: Verdict
    var reason: String
    var accepted: Bool?

    var totalMin: Double { pickupMin + tripMin }
    var totalKm: Double { pickupKm + tripKm }
}

/// Metas do motorista. Campo vazio (nil) = não usado no cálculo.
struct Goals: Codable, Equatable {
    var minPerKm: Double? = 1.30
    var idealPerKm: Double? = 1.70
    var minPerHour: Double? = 30
    var idealPerHour: Double? = 45
    var minRating: Double? = 4.70
    var maxPickupKm: Double? = 6
    var costPerKm: Double? = nil
    var useNet: Bool = false
}

struct Heartbeat: Codable {
    var date: Date
    var frames: Int
    var shared: Bool
    var lastOffer: Date?
}

enum Fmt {
    static let br = Locale(identifier: "pt_BR")

    static func num(_ v: Double, _ d: Int = 2) -> String {
        let f = NumberFormatter()
        f.locale = br
        f.minimumFractionDigits = d
        f.maximumFractionDigits = d
        return f.string(from: NSNumber(value: v)) ?? String(format: "%.\(d)f", v)
    }

    static func money(_ v: Double) -> String {
        return "R$ " + num(v, 2)
    }
}
