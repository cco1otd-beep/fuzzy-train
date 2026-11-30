import SwiftUI
import ReplayKit
import PhotosUI

/// Botão oficial do iOS para iniciar a transmissão de tela.
struct BroadcastPicker: UIViewRepresentable {
    func makeUIView(context: Context) -> RPSystemBroadcastPickerView {
        let v = RPSystemBroadcastPickerView(frame: CGRect(x: 0, y: 0, width: 50, height: 50))
        v.preferredExtension = Shared.extensionBundleID()
        v.showsMicrophoneButton = false
        return v
    }

    func updateUIView(_ uiView: RPSystemBroadcastPickerView, context: Context) {}
}

struct TestResult {
    var text: String
    var parsed: ParsedOffer?
    var offer: Offer?
}

struct HomeView: View {
    @EnvironmentObject var model: AppModel
    @State private var pickerItem: PhotosPickerItem? = nil
    @State private var test: TestResult? = nil
    @State private var testing = false
    @State private var copied = false

    private var beatAge: Double? {
        guard let hb = model.heartbeat else { return nil }
        return Date().timeIntervalSince(hb.date)
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Estado") {
                    if let age = beatAge, age < 8 {
                        Label("Leitura ativa", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    } else {
                        Label("Transmissão desligada", systemImage: "pause.circle")
                            .foregroundStyle(.secondary)
                    }
                    if Store.shared.isShared {
                        Label("Compartilhamento com a leitura: OK", systemImage: "link")
                            .font(.footnote)
                    } else {
                        Label("Sem compartilhamento com a leitura (metas e histórico podem não aparecer)",
                              systemImage: "exclamationmark.triangle")
                            .font(.footnote)
                            .foregroundStyle(.orange)
                    }
                    Text("Ofertas no histórico: \(model.offers.count)")
                        .font(.footnote)
                }

                Section("Ligar a leitura") {
                    HStack {
                        Text("Toque no ícone para iniciar")
                        Spacer()
                        BroadcastPicker().frame(width: 50, height: 50)
                    }
                    Text("Escolha “Pega ou Larga Leitor” e toque em Iniciar transmissão. Depois abra o app do Uber ou da 99. O aviso aparece como notificação no topo da tela.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Testar com um print") {
                    PhotosPicker(selection: $pickerItem, matching: .images) {
                        Label("Escolher print de uma oferta", systemImage: "photo")
                    }
                    if testing {
                        ProgressView()
                    }
                    if let t = test {
                        if let o = t.offer {
                            OfferCard(offer: o)
                            if let p = t.parsed {
                                Text("Lido como: \(p.platform) \(p.category) · busca \(Fmt.num(p.pickupKm, 1)) km / \(Fmt.num(p.pickupMin, 0)) min · viagem \(Fmt.num(p.tripKm, 1)) km / \(Fmt.num(p.tripMin, 0)) min")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                        } else {
                            Text("Não consegui ler a oferta neste print.")
                                .foregroundStyle(.red)
                        }
                        DisclosureGroup("Texto lido") {
                            Text(t.text.isEmpty ? "(nada)" : t.text)
                                .font(.system(.footnote, design: .monospaced))
                                .textSelection(.enabled)
                        }
                    }
                }

                Section("Diagnóstico") {
                    if model.lastOCR.isEmpty {
                        Text("Nenhum texto lido ainda pela transmissão.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } else {
                        Text(model.lastOCR)
                            .font(.system(.footnote, design: .monospaced))
                            .textSelection(.enabled)
                        Button(copied ? "Copiado" : "Copiar texto lido") {
                            UIPasteboard.general.string = model.lastOCR
                            copied = true
                        }
                    }
                }
            }
            .navigationTitle("Pega ou Larga")
            .onChange(of: pickerItem) { _, item in
                if let item = item {
                    runTest(item)
                }
            }
        }
    }

    private func runTest(_ item: PhotosPickerItem) {
        testing = true
        test = nil
        let goals = model.goals
        Task {
            var result = TestResult(text: "", parsed: nil, offer: nil)
            if let data = try? await item.loadTransferable(type: Data.self),
               let ui = UIImage(data: data),
               let ci = CIImage(image: ui) {
                let r = await Task.detached(priority: .userInitiated) { () -> TestResult in
                    let a = OCR.analyze(ci)
                    let text = a.lines.sorted { $0.box.midY > $1.box.midY }.map { $0.text }.joined(separator: "\n")
                    if let p = a.parsed {
                        return TestResult(text: text, parsed: p, offer: Evaluator.evaluate(p, goals: goals))
                    }
                    return TestResult(text: text, parsed: nil, offer: nil)
                }.value
                result = r
            }
            await MainActor.run {
                test = result
                testing = false
            }
        }
    }
}
