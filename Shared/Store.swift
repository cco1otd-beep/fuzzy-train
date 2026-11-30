import Foundation

/// Descobre onde guardar os arquivos compartilhados entre o app e a extensão.
enum Shared {
    /// Lê o App Group real a partir do perfil embutido (funciona mesmo quando
    /// o instalador troca o identificador do app).
    static func appGroupID() -> String? {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url),
              let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8)) else {
            return nil
        }
        let plistData = data.subdata(in: start.lowerBound..<end.upperBound)
        guard let obj = try? PropertyListSerialization.propertyList(from: plistData, options: [], format: nil) as? [String: Any],
              let ents = obj["Entitlements"] as? [String: Any],
              let groups = ents["com.apple.security.application-groups"] as? [String],
              let first = groups.first else {
            return nil
        }
        return first
    }

    static func container() -> (url: URL, shared: Bool) {
        let fm = FileManager.default
        var ids: [String] = []
        if let g = appGroupID() { ids.append(g) }
        ids.append("group.br.jonas.corridapro")
        for id in ids {
            if let u = fm.containerURL(forSecurityApplicationGroupIdentifier: id) {
                return (u, true)
            }
        }
        let docs = fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return (docs, false)
    }

    /// Identificador da extensão de transmissão, lido de dentro do app.
    static func extensionBundleID() -> String? {
        guard let plugins = Bundle.main.builtInPlugInsURL,
              let items = try? FileManager.default.contentsOfDirectory(at: plugins, includingPropertiesForKeys: nil) else {
            return nil
        }
        for u in items where u.pathExtension == "appex" {
            if let b = Bundle(url: u), let id = b.bundleIdentifier { return id }
        }
        return nil
    }
}

final class Store {
    static let shared = Store()

    let dir: URL
    let isShared: Bool

    init() {
        let c = Shared.container()
        dir = c.url
        isShared = c.shared
    }

    private var goalsURL: URL { dir.appendingPathComponent("goals.json") }
    private var offersURL: URL { dir.appendingPathComponent("offers.json") }
    private var beatURL: URL { dir.appendingPathComponent("heartbeat.json") }
    private var ocrURL: URL { dir.appendingPathComponent("lastocr.txt") }

    private func encoder() -> JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }

    private func decoder() -> JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }

    // Metas
    func loadGoals() -> Goals {
        guard let data = try? Data(contentsOf: goalsURL),
              let g = try? decoder().decode(Goals.self, from: data) else {
            return Goals()
        }
        return g
    }

    func saveGoals(_ g: Goals) {
        if let data = try? encoder().encode(g) {
            try? data.write(to: goalsURL, options: .atomic)
        }
    }

    // Ofertas
    func loadOffers() -> [Offer] {
        guard let data = try? Data(contentsOf: offersURL),
              let list = try? decoder().decode([Offer].self, from: data) else {
            return []
        }
        return list
    }

    private func saveOffers(_ list: [Offer]) {
        let trimmed = list.count > 5000 ? Array(list.suffix(5000)) : list
        if let data = try? encoder().encode(trimmed) {
            try? data.write(to: offersURL, options: .atomic)
        }
    }

    func append(_ offer: Offer) {
        var list = loadOffers()
        list.append(offer)
        saveOffers(list)
    }

    func setAccepted(id: UUID, accepted: Bool?) {
        var list = loadOffers()
        if let i = list.firstIndex(where: { $0.id == id }) {
            list[i].accepted = accepted
            saveOffers(list)
        }
    }

    func clearOffers() {
        saveOffers([])
    }

    // Sinal de vida da extensão
    func writeHeartbeat(_ h: Heartbeat) {
        if let data = try? encoder().encode(h) {
            try? data.write(to: beatURL, options: .atomic)
        }
    }

    func readHeartbeat() -> Heartbeat? {
        guard let data = try? Data(contentsOf: beatURL) else { return nil }
        return try? decoder().decode(Heartbeat.self, from: data)
    }

    func clearHeartbeat() {
        try? FileManager.default.removeItem(at: beatURL)
    }

    // Último texto lido (para diagnóstico)
    func writeLastOCR(_ lines: [OCRLine]) {
        let text = lines.map { $0.text }.joined(separator: "\n")
        try? text.write(to: ocrURL, atomically: true, encoding: .utf8)
    }

    func readLastOCR() -> String {
        return (try? String(contentsOf: ocrURL, encoding: .utf8)) ?? ""
    }
}
