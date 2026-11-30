import Foundation
import Vision
import CoreImage

enum OCR {
    /// Recorta a parte de baixo da tela (onde fica o cartão da oferta) e reduz o tamanho,
    /// para gastar pouca memória e ler rápido.
    static func prepare(_ image: CIImage, bottomFraction: CGFloat, targetWidth: CGFloat = 900) -> CIImage {
        let e = image.extent
        guard e.width > 0, e.height > 0 else { return image }
        let crop = CGRect(x: e.minX, y: e.minY, width: e.width, height: e.height * bottomFraction)
        let scale = min(1.0, targetWidth / e.width)
        return image
            .cropped(to: crop)
            .transformed(by: CGAffineTransform(translationX: -crop.minX, y: -crop.minY))
            .transformed(by: CGAffineTransform(scaleX: scale, y: scale))
    }

    static func recognize(_ image: CIImage) -> [OCRLine] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        let handler = VNImageRequestHandler(ciImage: image, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return []
        }
        var out: [OCRLine] = []
        let results = (request.results as? [VNRecognizedTextObservation]) ?? []
        for obs in results {
            if let c = obs.topCandidates(1).first {
                out.append(OCRLine(text: c.string, box: obs.boundingBox))
            }
        }
        return out
    }

    /// Usado no teste com print: tenta só a parte de baixo e, se não achar, a tela inteira.
    static func analyze(_ image: CIImage) -> (lines: [OCRLine], parsed: ParsedOffer?) {
        let a = recognize(prepare(image, bottomFraction: 0.65))
        if let p = OfferParser.parse(lines: a) { return (a, p) }
        let b = recognize(prepare(image, bottomFraction: 1.0))
        return (b, OfferParser.parse(lines: b))
    }
}
