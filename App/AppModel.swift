import SwiftUI

final class AppModel: ObservableObject {
    @Published var offers: [Offer] = []
    @Published var heartbeat: Heartbeat? = nil
    @Published var lastOCR: String = ""
    @Published var goals: Goals = Goals() {
        didSet {
            if goals != oldValue {
                Store.shared.saveGoals(goals)
            }
        }
    }

    init() {
        goals = Store.shared.loadGoals()
        reload()
    }

    func reload() {
        let list = Store.shared.loadOffers()
        if list != offers { offers = list }
        heartbeat = Store.shared.readHeartbeat()
        lastOCR = Store.shared.readLastOCR()
    }

    func setAccepted(_ offer: Offer, _ value: Bool?) {
        Store.shared.setAccepted(id: offer.id, accepted: value)
        reload()
    }

    func clearHistory() {
        Store.shared.clearOffers()
        reload()
    }
}

extension Verdict {
    var color: Color {
        switch self {
        case .aceita: return .green
        case .talvez: return .orange
        case .naoPega: return .red
        }
    }
}

/// Cartão resumido de uma oferta, usado no histórico e no teste.
struct OfferCard: View {
    let offer: Offer

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("\(offer.verdict.emoji) \(offer.verdict.rawValue)")
                    .font(.headline)
                    .foregroundStyle(offer.verdict.color)
                Spacer()
                Text(Fmt.money(offer.price)).font(.headline)
            }
            Text("R$ \(Fmt.num(offer.perKm))/km · R$ \(Fmt.num(offer.perHour, 0))/h")
                .font(.subheadline)
            Text("\(Fmt.num(offer.totalKm, 1)) km · \(Fmt.num(offer.totalMin, 0)) min · busca \(Fmt.num(offer.pickupKm, 1)) km"
                 + (offer.rating != nil ? " · nota \(Fmt.num(offer.rating ?? 0))" : ""))
                .font(.footnote)
                .foregroundStyle(.secondary)
            Text(offer.reason)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}
