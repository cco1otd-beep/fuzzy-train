import Foundation
import Vision
import CoreImage

enum OCR {
    /// Reduz o tamanho da imagem (e, se quiser, recorta a parte de baixo) para gastar pouca
    /// memória e ler rápido.
    static func prepare(_ image: CIImage, bottomFraction: CGFloat = 1.0, targetWidth: CGFloat = 800) -> CIImage {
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

    /// Lê a tela inteira (as ofertas podem estar no topo, no meio ou embaixo).
    static func analyze(_ image: CIImage) -> (lines: [OCRLine], parsed: [ParsedOffer]) {
        let lines = recognize(prepare(image))
        return (lines, OfferParser.parseAll(lines: lines))
    }
}
