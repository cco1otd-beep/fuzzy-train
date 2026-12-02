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

/// Lê as ofertas do Uber e da 99. Funciona com um cartão ou vários na mesma tela
/// (lista "Solicitações" da 99, "Radar de viagens" do Uber).
enum OfferParser {
    private static func rx(_ pattern: String) -> NSRegularExpression {
        return try! NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
    }

    // "R$ 44,02", "R$7,70", "R$ 14" no começo da linha. Ignora "R$1,21/km" e "R$ 12,07, 3.3 km".
    private static let priceRx = rx("^\\s*R[$S]\\s*(\\d[\\d.]*(?:,\\d{2})?)(?![\\d,.]|\\s*/)")
    // "5 min • 2.4 km", "45 minutos • 29.1 km", "4 min (912 m)", "(3 min 2,3 km)", "1 h 5 min • 40 km"
    private static let legRx = rx("(?:(\\d+)\\s*h\\s*)?(\\d+)\\s*(?:minutos?|min)\\b\\D{0,6}?(\\d+(?:[.,]\\d+)?)\\s*(km|m)\\b")
    // 99: "4,95 • 247 corridas"
    private static let ratingCorridasRx = rx("(\\d[.,]\\d{1,2})\\s*[•·.]?\\s*(\\d+)\\s*corridas")
    // Uber: "4,87 (330)"
    private static let ratingRx = rx("(\\d[.,]\\d{1,2})\\s*\\((\\d+)\\)")
    private static let ratingLooseRx = rx("^[^\\d]{0,2}([1-5][.,]\\d{1,2})$")
    private static let categoryRx = rx("(UberX|Comfort|Black|Uber Moto|Moto|Envios|Flash|Priority|Taxi|Pop Nova|Pop|Plus|Turbo|El[eé]trico|XL)")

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

    static func parseAll(lines: [OCRLine]) -> [ParsedOffer] {
        // de cima para baixo
        let sorted = lines.sorted { $0.box.midY > $1.box.midY }

        // candidatos a "valor da corrida"
        var cands: [(idx: Int, value: Double, h: CGFloat)] = []
        for (i, l) in sorted.enumerated() {
            if let g = groups(priceRx, in: l.text), g.count > 1, let s = g[1] {
                let v = parsePrice(s)
                if v > 0 {
                    cands.append((idx: i, value: v, h: l.box.height))
                }
            }
        }
        guard let maxH = cands.map({ $0.h }).max() else { return [] }

        // o valor da corrida é a letra grande (descarta "R$1,71 Tarifa base..." e similares)
        let mains = cands.filter { $0.h >= maxH * 0.75 }

        var result: [ParsedOffer] = []
        for (k, c) in mains.enumerated() {
            let end = (k + 1 < mains.count) ? mains[k + 1].idx : sorted.count
            let card = Array(sorted[c.idx..<end])
            let from = max(0, c.idx - 3)
            let above = Array(sorted[from..<c.idx])
            if let p = build(price: c.value, card: card, above: above) {
                result.append(p)
            }
        }
        return result
    }

    private static func build(price: Double, card: [OCRLine], above: [OCRLine]) -> ParsedOffer? {
        struct Leg {
            var min: Double
            var km: Double
            var isTotal: Bool
        }

        var legs: [Leg] = []
        for l in card {
            if let g = groups(legRx, in: l.text), g.count > 4, let mS = g[2], let dS = g[3] {
                let h = g[1].flatMap { Double($0) } ?? 0
                let minutes = (Double(mS) ?? 0) + h * 60
                var dist = num(dS)
                if (g[4] ?? "km").lowercased() == "m" { dist = dist / 1000.0 }
                let lower = l.text.lowercased()
                let isTotal = lower.contains("est. de") || lower.contains("est de") || lower.contains("/km")
                legs.append(Leg(min: minutes, km: dist, isTotal: isTotal))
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

        // nota do passageiro
        var rating: Double? = nil
        var ratingCount: Int? = nil
        for l in card {
            if let g = groups(ratingCorridasRx, in: l.text), g.count > 2, let r = g[1] {
                rating = num(r)
                ratingCount = g[2].flatMap { Int($0) }
                break
            }
            if let g = groups(ratingRx, in: l.text), g.count > 2, let r = g[1] {
                rating = num(r)
                ratingCount = g[2].flatMap { Int($0) }
                break
            }
        }
        if rating == nil {
            for l in card {
                let s = l.text.trimmingCharacters(in: .whitespaces)
                let low = s.lowercased()
                if s.contains("R") || low.contains("km") || low.contains("min") { continue }
                if let g = groups(ratingLooseRx, in: s), g.count > 1, let r = g[1] {
                    rating = num(r)
                    break
                }
            }
        }

        // categoria: texto curto logo acima do valor
        var category = ""
        for l in above.reversed() {
            if l.text.count <= 30, let g = groups(categoryRx, in: l.text), g.count > 1, let c = g[1] {
                category = c
                break
            }
        }

        // plataforma
        let text = (card.map { $0.text } + above.map { $0.text }).joined(separator: " | ").lowercased()
        var platform = "?"
        if text.contains("est. de") || text.contains("tenho interesse") || text.contains("uber") {
            platform = "Uber"
        } else if text.contains("corridas") || text.contains("escolher") || text.contains("pgto")
                    || text.contains("tarifa base") || text.contains("99") {
            platform = "99"
        }

        return ParsedOffer(platform: platform, category: category, price: price,
                           pickupMin: p.min, pickupKm: p.km, tripMin: t.min, tripKm: t.km,
                           rating: rating, ratingCount: ratingCount)
    }
}
