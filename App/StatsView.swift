import SwiftUI

enum StatsPeriod: String, CaseIterable, Identifiable {
    case hoje = "Hoje"
    case semana = "7 dias"
    case tudo = "Tudo"

    var id: String { rawValue }
}

struct Agg {
    var count = 0
    var sumPrice = 0.0
    var sumKm = 0.0
    var sumMin = 0.0
    var ratings: [Double] = []

    init(_ list: [Offer]) {
        count = list.count
        for o in list {
            sumPrice += o.price
            sumKm += o.totalKm
            sumMin += o.totalMin
            if let r = o.rating { ratings.append(r) }
        }
    }

    var perKm: Double { sumKm > 0 ? sumPrice / sumKm : 0 }
    var perHour: Double { sumMin > 0 ? sumPrice / (sumMin / 60) : 0 }
    var avgPrice: Double { count > 0 ? sumPrice / Double(count) : 0 }
    var avgKm: Double { count > 0 ? sumKm / Double(count) : 0 }
    var avgRating: Double? { ratings.isEmpty ? nil : ratings.reduce(0, +) / Double(ratings.count) }
}

struct StatsView: View {
    @EnvironmentObject var model: AppModel
    @State private var period: StatsPeriod = .hoje

    private var offers: [Offer] {
        let now = Date()
        switch period {
        case .hoje:
            return model.offers.filter { Calendar.current.isDate($0.date, inSameDayAs: now) }
        case .semana:
            let from = now.addingTimeInterval(-7 * 24 * 3600)
            return model.offers.filter { $0.date >= from }
        case .tudo:
            return model.offers
        }
    }

    @ViewBuilder
    private func block(_ title: String, _ a: Agg) -> some View {
        Section(title) {
            if a.count == 0 {
                Text("Sem dados").foregroundStyle(.secondary)
            } else {
                LabeledContent("Ofertas", value: "\(a.count)")
                LabeledContent("Valor médio", value: Fmt.money(a.avgPrice))
                LabeledContent("R$/km médio", value: Fmt.num(a.perKm))
                LabeledContent("R$/hora médio", value: Fmt.num(a.perHour, 0))
                LabeledContent("Distância média", value: "\(Fmt.num(a.avgKm, 1)) km")
                if let r = a.avgRating {
                    LabeledContent("Nota média do passageiro", value: Fmt.num(r))
                }
            }
        }
    }

    var body: some View {
        let all = offers
        let acc = all.filter { $0.accepted == true }
        let rec = all.filter { $0.accepted == false }
        let aAll = Agg(all)
        let aAcc = Agg(acc)

        NavigationStack {
            List {
                Picker("Período", selection: $period) {
                    ForEach(StatsPeriod.allCases) { p in
                        Text(p.rawValue).tag(p)
                    }
                }
                .pickerStyle(.segmented)

                block("Média geral (aceitas ou não)", aAll)

                Section("Veredito do app") {
                    LabeledContent("🟢 ACEITA", value: "\(all.filter { $0.verdict == .aceita }.count)")
                    LabeledContent("🟡 TALVEZ", value: "\(all.filter { $0.verdict == .talvez }.count)")
                    LabeledContent("🔴 NÃO PEGA", value: "\(all.filter { $0.verdict == .naoPega }.count)")
                }

                Section("Corridas aceitas") {
                    if acc.isEmpty {
                        Text("Marque “Aceitei” no histórico ou na notificação.")
                            .foregroundStyle(.secondary)
                    } else {
                        LabeledContent("Quantidade", value: "\(aAcc.count)")
                        LabeledContent("Total ganho", value: Fmt.money(aAcc.sumPrice))
                        LabeledContent("Km rodados", value: Fmt.num(aAcc.sumKm, 1))
                        LabeledContent("Tempo", value: "\(Fmt.num(aAcc.sumMin / 60, 1)) h")
                        LabeledContent("R$/km", value: Fmt.num(aAcc.perKm))
                        LabeledContent("R$/hora", value: Fmt.num(aAcc.perHour, 0))
                        if aAll.count > 0 {
                            LabeledContent("Taxa de aceite",
                                           value: "\(Fmt.num(Double(aAcc.count) / Double(aAll.count) * 100, 0))%")
                        }
                    }
                }

                block("Recusadas", Agg(rec))

                Section("Por plataforma") {
                    ForEach(["Uber", "99"], id: \.self) { name in
                        let a = Agg(all.filter { $0.platform == name })
                        if a.count > 0 {
                            LabeledContent(name, value: "R$ \(Fmt.num(a.perKm))/km · R$ \(Fmt.num(a.perHour, 0))/h · \(a.count)")
                        }
                    }
                }
            }
            .navigationTitle("Resumo")
        }
    }
}
