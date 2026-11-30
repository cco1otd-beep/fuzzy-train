import SwiftUI

enum HistFilter: String, CaseIterable, Identifiable {
    case todas = "Todas"
    case aceitas = "Aceitas"
    case recusadas = "Recusadas"
    case pendentes = "Sem marca"

    var id: String { rawValue }
}

struct HistoryView: View {
    @EnvironmentObject var model: AppModel
    @State private var filter: HistFilter = .todas
    @State private var confirmClear = false

    private var list: [Offer] {
        let sorted = model.offers.sorted { $0.date > $1.date }
        switch filter {
        case .todas: return sorted
        case .aceitas: return sorted.filter { $0.accepted == true }
        case .recusadas: return sorted.filter { $0.accepted == false }
        case .pendentes: return sorted.filter { $0.accepted == nil }
        }
    }

    private var csv: String {
        let df = DateFormatter()
        df.locale = Fmt.br
        df.dateFormat = "dd/MM/yyyy HH:mm"
        var out = "data;plataforma;categoria;valor;km_total;min_total;km_busca;nota;r_por_km;r_por_hora;veredito;situacao\n"
        for o in model.offers.sorted(by: { $0.date < $1.date }) {
            let sit = o.accepted == true ? "aceita" : (o.accepted == false ? "recusada" : "")
            let nota = o.rating.map { Fmt.num($0) } ?? ""
            let cols: [String] = [
                df.string(from: o.date), o.platform, o.category,
                Fmt.num(o.price), Fmt.num(o.totalKm, 1), Fmt.num(o.totalMin, 0), Fmt.num(o.pickupKm, 1),
                nota, Fmt.num(o.perKm), Fmt.num(o.perHour, 0), o.verdict.rawValue, sit
            ]
            out += cols.joined(separator: ";") + "\n"
        }
        return out
    }

    var body: some View {
        NavigationStack {
            List {
                Picker("Filtro", selection: $filter) {
                    ForEach(HistFilter.allCases) { f in
                        Text(f.rawValue).tag(f)
                    }
                }
                .pickerStyle(.segmented)

                ForEach(list) { o in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("\(o.platform) \(o.category)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(o.date, format: .dateTime.day().month().hour().minute())
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        OfferCard(offer: o)
                        HStack(spacing: 8) {
                            Button("✅ Aceitei") { model.setAccepted(o, true) }
                                .buttonStyle(.bordered)
                                .tint(o.accepted == true ? .green : .gray)
                            Button("❌ Recusei") { model.setAccepted(o, false) }
                                .buttonStyle(.bordered)
                                .tint(o.accepted == false ? .red : .gray)
                        }
                        .font(.footnote)
                    }
                    .padding(.vertical, 2)
                }
            }
            .navigationTitle("Histórico")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    ShareLink(item: csv, subject: Text("Corridas")) {
                        Image(systemName: "square.and.arrow.up")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .destructive) { confirmClear = true } label: {
                        Image(systemName: "trash")
                    }
                }
            }
            .confirmationDialog("Apagar todo o histórico?", isPresented: $confirmClear, titleVisibility: .visible) {
                Button("Apagar tudo", role: .destructive) { model.clearHistory() }
                Button("Cancelar", role: .cancel) {}
            }
            .overlay {
                if list.isEmpty {
                    Text("Nenhuma oferta aqui ainda.")
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}
