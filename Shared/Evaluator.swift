import Foundation

enum Evaluator {
    static func evaluate(_ p: ParsedOffer, goals g: Goals) -> Offer {
        let km = max(p.totalKm, 0.1)
        let hours = max(p.totalMin, 1) / 60.0
        let cost = (g.costPerKm ?? 0) * km

        let perKm = p.price / km
        let perHour = p.price / hours
        let netPerKm = (p.price - cost) / km
        let netPerHour = (p.price - cost) / hours

        let useNet = g.useNet && g.costPerKm != nil
        let mKm = useNet ? netPerKm : perKm
        let mHour = useNet ? netPerHour : perHour
        let tag = useNet ? " (líquido)" : ""

        var bad: [String] = []
        var low: [String] = []

        if let m = g.minPerKm, mKm < m {
            bad.append("R$/km\(tag) \(Fmt.num(mKm)) abaixo do mínimo \(Fmt.num(m))")
        } else if let i = g.idealPerKm, mKm < i {
            low.append("R$/km\(tag) \(Fmt.num(mKm)) abaixo do ideal \(Fmt.num(i))")
        }

        if let m = g.minPerHour, mHour < m {
            bad.append("R$/h\(tag) \(Fmt.num(mHour, 0)) abaixo do mínimo \(Fmt.num(m, 0))")
        } else if let i = g.idealPerHour, mHour < i {
            low.append("R$/h\(tag) \(Fmt.num(mHour, 0)) abaixo do ideal \(Fmt.num(i, 0))")
        }

        if let m = g.minRating, let r = p.rating, r < m {
            bad.append("nota \(Fmt.num(r)) abaixo de \(Fmt.num(m))")
        }

        if let m = g.maxPickupKm, p.pickupKm > m {
            bad.append("busca de \(Fmt.num(p.pickupKm, 1)) km (máx. \(Fmt.num(m, 1)))")
        }

        let hasGoals = g.minPerKm != nil || g.idealPerKm != nil || g.minPerHour != nil
            || g.idealPerHour != nil || g.minRating != nil || g.maxPickupKm != nil

        var verdict: Verdict
        var reason: String
        if !hasGoals {
            verdict = .talvez
            reason = "Defina suas metas na aba Metas"
        } else if !bad.isEmpty {
            verdict = .naoPega
            reason = bad.joined(separator: "; ")
        } else if !low.isEmpty {
            verdict = .talvez
            reason = low.joined(separator: "; ")
        } else {
            verdict = .aceita
            reason = "Dentro de todas as metas"
        }

        return Offer(id: UUID(), date: Date(), platform: p.platform, category: p.category,
                     price: p.price, pickupMin: p.pickupMin, pickupKm: p.pickupKm,
                     tripMin: p.tripMin, tripKm: p.tripKm,
                     rating: p.rating, ratingCount: p.ratingCount,
                     perKm: perKm, perHour: perHour, netPerKm: netPerKm, netPerHour: netPerHour,
                     verdict: verdict, reason: reason, accepted: nil)
    }
}
