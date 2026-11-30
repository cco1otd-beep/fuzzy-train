import Foundation
import CoreGraphics

/// Uma linha de texto reconhecida na tela (caixa normalizada, origem embaixo à esquerda).
struct OCRLine {
    let text: String
    let box: CGRect
}

struct ParsedOffer {
    var platform: String
    var category: String
    var price: Double
    var pickupMin: Double
    var pickupKm: Double
    var tripMin: Double
    var tripKm: Double
    var rating: Double?
    var ratingCount: Int?

    var totalMin: Double { pickupMin + tripMin }
    var totalKm: Double { pickupKm + tripKm }
}

enum OfferParser {
    private static func rx(_ pattern: String) -> NSRegularExpression {
        return try! NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
    }

    // "R$ 44,02" sozinho na linha (o valor grande da oferta)
    private static let priceRx = rx("^\\s*R[$S]\\s*(\\d[\\d.]*[,.]\\d{2})\\s*$")
    // "5 min • 2.4 km", "45 minutos • 29.1 km", "1 h 5 min • 40 km", "5Min(2,5km)"
    private static let legRx = rx("(?:(\\d+)\\s*h\\s*)?(\\d+)\\s*(?:minutos?|min)\\b\\D{0,6}?(\\d+(?:[.,]\\d+)?)\\s*km")
    // "4,87 (330)"
    private static let ratingRx = rx("(\\d[.,]\\d{1,2})\\s*\\((\\d+)\\)")
    // nota solta, ex.: "4,8"
    private static let ratingLooseRx = rx("^[^\\d]{0,2}([1-5][.,]\\d{1,2})$")
    private static let categoryRx = rx("(UberX|Comfort|Black|Uber Moto|Moto|Envios|Flash|Priority|Taxi|El[eé]trico|XL)")

    private static func groups(_ r: NSRegularExpression, in s: String) -> [String?]? {
        let ns = s as NSString
        guard let m = r.firstMatch(in: s, options: [], range: NSRange(location: 0, length: ns.length)) else {
            return nil
        }
        var out: [String?] = []
        for i in 0..<m.numberOfRanges {
            let rg = m.range(at: i)
            out.append(rg.location == NSNotFound ? nil : ns.substring(with: rg))
        }
        return out
    }

    private static func num(_ s: String) -> Double {
        return Double(s.replacingOccurrences(of: ",", with: ".")) ?? 0
    }

    private static func parsePrice(_ s: String) -> Double {
        var t = s
        if t.contains(",") { t = t.replacingOccurrences(of: ".", with: "") }
        return num(t)
    }

    static func parse(lines: [OCRLine]) -> ParsedOffer? {
        // de cima para baixo
        let sorted = lines.sorted { $0.box.midY > $1.box.midY }

        // valor: a linha "R$ xx,xx" com maior altura de letra
        var bestPrice: Double? = nil
        var bestHeight: CGFloat = 0
        for l in sorted {
            if let g = groups(priceRx, in: l.text), g.count > 1, let s = g[1] {
                let v = parsePrice(s)
                if v > 0 && (bestPrice == nil || l.box.height > bestHeight) {
                    bestPrice = v
                    bestHeight = l.box.height
                }
            }
        }
        guard let price = bestPrice else { return nil }

        // trechos "tempo • distância"
        struct Leg { var min: Double; var km: Double; var isTotal: Bool }
        var legs: [Leg] = []
        for l in sorted {
            if let g = groups(legRx, in: l.text), g.count > 3, let mS = g[2], let kS = g[3] {
                let h = g[1].flatMap { Double($0) } ?? 0
                let minutes = (Double(mS) ?? 0) + h * 60
                let lower = l.text.lowercased()
                let isTotal = lower.contains("est") || lower.contains("/km")
                legs.append(Leg(min: minutes, km: num(kS), isTotal: isTotal))
            }
        }

        var pickup: Leg? = nil
        var trip: Leg? = nil
        let others = legs.filter { !$0.isTotal }
        if others.count >= 2 {
            pickup = others[0]
            trip = others[1]
        } else if legs.count >= 3 {
            pickup = legs[1]
            trip = legs[2]
        }
        guard let p = pickup, let t = trip else { return nil }
        if t.km <= 0 && p.km <= 0 { return nil }

        // nota
        var rating: Double? = nil
        var ratingCount: Int? = nil
        for l in sorted {
            if let g = groups(ratingRx, in: l.text), g.count > 2, let r = g[1] {
                rating = num(r)
                ratingCount = g[2].flatMap { Int($0) }
                break
            }
        }
        if rating == nil {
            for l in sorted {
                let t = l.text.trimmingCharacters(in: .whitespaces)
                if t.contains("R") || t.lowercased().contains("km") || t.lowercased().contains("min") { continue }
                if let g = groups(ratingLooseRx, in: t), g.count > 1, let r = g[1] {
                    rating = num(r)
                    break
                }
            }
        }

        let joined = sorted.map { $0.text }.joined(separator: " | ")
        let lowerAll = joined.lowercased()

        var category = ""
        if let g = groups(categoryRx, in: joined), g.count > 1, let c = g[1] {
            category = c
        }

        var platform = "?"
        if lowerAll.contains("uber") || lowerAll.contains("est. de") || lowerAll.contains("tenho interesse") {
            platform = "Uber"
        } else if lowerAll.contains("por km") || lowerAll.contains("99") || lowerAll.contains("toque para aceitar") {
            platform = "99"
        }

        return ParsedOffer(platform: platform, category: category, price: price,
                           pickupMin: p.min, pickupKm: p.km, tripMin: t.min, tripKm: t.km,
                           rating: rating, ratingCount: ratingCount)
    }
}
