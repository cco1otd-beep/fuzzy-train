import ReplayKit
import UserNotifications
import CoreImage
import CoreMedia
import ImageIO

/// Recebe a tela do iPhone durante a transmissão, lê a oferta e avisa com uma notificação.
class SampleHandler: RPBroadcastSampleHandler {
    private let store = Store.shared
    private var frames = 0
    private var lastRun = Date.distantPast
    private var lastBeat = Date.distantPast
    private var seen: [String: Date] = [:]
    private var lastOfferDate: Date? = nil

    override func broadcastStarted(withSetupInfo setupInfo: [String: NSObject]?) {
        store.writeHeartbeat(Heartbeat(date: Date(), frames: 0, shared: store.isShared, lastOffer: nil))
    }

    override func broadcastFinished() {
        store.clearHeartbeat()
    }

    override func processSampleBuffer(_ sampleBuffer: CMSampleBuffer, with sampleBufferType: RPSampleBufferType) {
        guard sampleBufferType == .video else { return }
        frames += 1
        let now = Date()

        if now.timeIntervalSince(lastBeat) > 2 {
            lastBeat = now
            store.writeHeartbeat(Heartbeat(date: now, frames: frames, shared: store.isShared, lastOffer: lastOfferDate))
        }

        // lê no máximo ~1,5 quadro por segundo
        if now.timeIntervalSince(lastRun) < 0.7 { return }
        lastRun = now

        autoreleasepool {
            handle(sampleBuffer)
        }
    }

    private func handle(_ sb: CMSampleBuffer) {
        guard let pb = CMSampleBufferGetImageBuffer(sb) else { return }
        var image = CIImage(cvPixelBuffer: pb)

        if let att = CMGetAttachment(sb, key: RPVideoSampleOrientationKey as CFString, attachmentModeOut: nil),
           let n = att as? NSNumber,
           let o = CGImagePropertyOrientation(rawValue: n.uint32Value) {
            image = image.oriented(o)
        }

        let lines = OCR.recognize(OCR.prepare(image))
        if lines.isEmpty { return }

        // guarda o texto lido quando há algum valor em R$ (ajuda a diagnosticar)
        if lines.contains(where: { $0.text.contains("R$") }) {
            store.writeLastOCR(lines)
        }

        let parsedList = OfferParser.parseAll(lines: lines)
        if parsedList.isEmpty { return }

        let now = Date()
        // esquece ofertas antigas da lista de repetidas
        seen = seen.filter { now.timeIntervalSince($0.value) < 90 }

        let goals = store.loadGoals()
        for parsed in parsedList {
            let key = String(format: "%@|%.2f|%.1f|%.1f", parsed.platform, parsed.price, parsed.pickupKm, parsed.tripKm)
            if seen[key] != nil { continue }
            seen[key] = now
            lastOfferDate = now

            let offer = Evaluator.evaluate(parsed, goals: goals)
            store.append(offer)
            notify(offer)
        }
    }

    private func notify(_ o: Offer) {
        let content = UNMutableNotificationContent()
        content.title = "\(o.verdict.emoji) \(o.verdict.rawValue) · \(Fmt.money(o.price)) · \(o.platform)"
        var body = "R$ \(Fmt.num(o.perKm))/km · R$ \(Fmt.num(o.perHour, 0))/h · \(Fmt.num(o.totalKm, 1)) km · \(Fmt.num(o.totalMin, 0)) min"
        body += " · busca \(Fmt.num(o.pickupKm, 1)) km"
        if let r = o.rating { body += " · nota \(Fmt.num(r))" }
        body += "\n\(o.reason)"
        content.body = body
        content.sound = UNNotificationSound.default
        content.categoryIdentifier = "OFERTA"
        content.userInfo = ["id": o.id.uuidString]
        let req = UNNotificationRequest(identifier: o.id.uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(req, withCompletionHandler: nil)
    }
}
