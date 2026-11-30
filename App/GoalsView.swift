import SwiftUI

struct GoalsView: View {
    @EnvironmentObject var model: AppModel

    private func field(_ title: String, _ unit: String, _ value: Binding<Double?>) -> some View {
        HStack {
            Text(title)
            Spacer()
            TextField("em branco", value: value, format: .number)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 110)
            Text(unit)
                .foregroundStyle(.secondary)
                .frame(width: 44, alignment: .leading)
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("Campo em branco = não usar essa meta. 🟢 ACEITA quando todas as metas ideais são atingidas, 🟡 TALVEZ quando passa do mínimo mas não do ideal, 🔴 NÃO PEGA quando algum mínimo não é atingido.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Por quilômetro") {
                    field("Mínimo", "R$/km", $model.goals.minPerKm)
                    field("Ideal", "R$/km", $model.goals.idealPerKm)
                }

                Section("Por hora") {
                    field("Mínimo", "R$/h", $model.goals.minPerHour)
                    field("Ideal", "R$/h", $model.goals.idealPerHour)
                }

                Section("Passageiro e busca") {
                    field("Nota mínima", "", $model.goals.minRating)
                    field("Busca máxima", "km", $model.goals.maxPickupKm)
                }

                Section("Custo do carro (opcional)") {
                    field("Custo por km", "R$/km", $model.goals.costPerKm)
                    Toggle("Comparar as metas pelo lucro líquido", isOn: $model.goals.useNet)
                        .disabled(model.goals.costPerKm == nil)
                    Text("Se você preencher o custo por km, o app mostra também o lucro líquido. Deixe em branco para usar só o valor bruto da corrida.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Metas")
            .scrollDismissesKeyboard(.interactively)
        }
    }
}
