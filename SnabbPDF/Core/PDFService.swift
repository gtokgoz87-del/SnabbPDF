import PDFKit
import UIKit

enum CompressionLevel: String, CaseIterable, Identifiable {
    case low, medium, high, extreme
    var id: String { rawValue }

    /// Pixels per PDF point (1.0 = 72 dpi).
    var scale: CGFloat {
        switch self {
        case .low: return 2.0       // ~144 dpi
        case .medium: return 1.5    // ~108 dpi
        case .high: return 1.15     // ~83 dpi
        case .extreme: return 0.85  // ~61 dpi, only used for "fit under X MB"
        }
    }

    var jpegQuality: CGFloat {
        switch self {
        case .low: return 0.7
        case .medium: return 0.55
        case .high: return 0.4
        case .extreme: return 0.3
        }
    }
}

/// Something placed on a page in the editor. `rect` is normalised (0...1, top-left origin).
struct Overlay: Identifiable {
    enum Kind {
        case image(UIImage)
        case text(String)
        case highlight
    }

    let id = UUID()
    var pageIndex: Int
    var kind: Kind
    var rect: CGRect

    var keepsAspect: Bool {
        if case .highlight = kind { return false }
        return true
    }
}

enum PDFService {
    static let a4 = CGSize(width: 595.2, height: 841.8)
    /// Font size = box height * textRatio (same rule on screen and in the PDF).
    static let textRatio: CGFloat = 0.75

    // MARK: - Page geometry & rendering

    static func displaySize(of page: PDFPage) -> CGSize {
        let size = page.bounds(for: .cropBox).size
        return abs(page.rotation) % 180 == 0 ? size : CGSize(width: size.height, height: size.width)
    }

    /// Draws a page into a UIKit-oriented (top-left origin) context.
    static func drawPage(_ page: PDFPage, in context: CGContext, size: CGSize) {
        context.saveGState()
        context.translateBy(x: 0, y: size.height)
        context.scaleBy(x: 1, y: -1)
        page.draw(with: .cropBox, to: context)
        context.restoreGState()
    }

    static func image(of page: PDFPage, scale: CGFloat) -> UIImage {
        let size = displaySize(of: page)
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { renderer in
            UIColor.white.setFill()
            renderer.fill(CGRect(origin: .zero, size: size))
            drawPage(page, in: renderer.cgContext, size: size)
        }
    }

    // MARK: - Images -> PDF

    static func pdfData(from images: [UIImage]) -> Data {
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: a4))
        return renderer.pdfData { context in
            for original in images {
                let image = jpegBacked(downscaled(original, maxPixel: 2200), quality: 0.75) ?? original
                let portrait = image.size.height >= image.size.width
                let width = portrait ? a4.width : a4.height
                let height = width * image.size.height / max(image.size.width, 1)
                let rect = CGRect(x: 0, y: 0, width: width, height: height)
                context.beginPage(withBounds: rect, pageInfo: [:])
                image.draw(in: rect)
            }
        }
    }

    // MARK: - Merge / organise

    static func merge(_ urls: [URL]) -> Data? {
        let output = PDFDocument()
        var sources: [PDFDocument] = []   // keep sources alive until written
        for url in urls {
            guard let doc = PDFDocument(url: url) else { continue }
            sources.append(doc)
            for index in 0..<doc.pageCount {
                if let page = doc.page(at: index)?.copy() as? PDFPage {
                    output.insert(page, at: output.pageCount)
                }
            }
        }
        let data = output.pageCount > 0 ? output.dataRepresentation() : nil
        sources.removeAll()
        return data
    }

    static func document(from pages: [PDFPage]) -> Data? {
        let output = PDFDocument()
        for page in pages {
            if let copy = page.copy() as? PDFPage {
                output.insert(copy, at: output.pageCount)
            }
        }
        return output.pageCount > 0 ? output.dataRepresentation() : nil
    }

    // MARK: - Compress

    static func compress(_ url: URL, level: CompressionLevel) -> Data? {
        guard let doc = PDFDocument(url: url) else { return nil }
        return rasterize(doc, level: level)
    }

    /// Tries levels from best to worst quality and returns the first that fits.
    static func compress(_ url: URL, toFit maxBytes: Int) -> Data? {
        guard let doc = PDFDocument(url: url) else { return nil }
        var smallest: Data?
        for level in CompressionLevel.allCases {
            let data = rasterize(doc, level: level)
            if data.count <= maxBytes { return data }
            smallest = data
        }
        return smallest
    }

    private static func rasterize(_ doc: PDFDocument, level: CompressionLevel) -> Data {
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: a4))
        return renderer.pdfData { context in
            for index in 0..<doc.pageCount {
                guard let page = doc.page(at: index) else { continue }
                let size = displaySize(of: page)
                let rendered = image(of: page, scale: level.scale)
                let jpeg = jpegBacked(rendered, quality: level.jpegQuality) ?? rendered
                let rect = CGRect(origin: .zero, size: size)
                context.beginPage(withBounds: rect, pageInfo: [:])
                jpeg.draw(in: rect)
            }
        }
    }

    // MARK: - Sign & annotate (burned into the page)

    static func flatten(_ doc: PDFDocument, overlays: [Overlay]) -> Data {
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: a4))
        return renderer.pdfData { context in
            for index in 0..<doc.pageCount {
                guard let page = doc.page(at: index) else { continue }
                let size = displaySize(of: page)
                context.beginPage(withBounds: CGRect(origin: .zero, size: size), pageInfo: [:])
                drawPage(page, in: context.cgContext, size: size)
                for overlay in overlays where overlay.pageIndex == index {
                    let rect = CGRect(x: overlay.rect.minX * size.width,
                                      y: overlay.rect.minY * size.height,
                                      width: overlay.rect.width * size.width,
                                      height: overlay.rect.height * size.height)
                    draw(overlay.kind, in: rect, context: context.cgContext)
                }
            }
        }
    }

    private static func draw(_ kind: Overlay.Kind, in rect: CGRect, context: CGContext) {
        switch kind {
        case .image(let image):
            image.draw(in: rect)
        case .text(let text):
            let font = UIFont.systemFont(ofSize: rect.height * textRatio)
            let origin = CGPoint(x: rect.minX, y: rect.minY + (rect.height - font.lineHeight) / 2)
            (text as NSString).draw(at: origin, withAttributes: [.font: font, .foregroundColor: UIColor.black])
        case .highlight:
            context.saveGState()
            context.setBlendMode(.multiply)
            UIColor(red: 1, green: 0.88, blue: 0, alpha: 0.45).setFill()
            context.fill(rect)
            context.restoreGState()
        }
    }

    // MARK: - PDF -> images

    static func exportImages(_ url: URL, png: Bool, name: String) -> [URL] {
        guard let doc = PDFDocument(url: url) else { return [] }
        let folder = temporaryFolder()
        var output: [URL] = []
        for index in 0..<doc.pageCount {
            guard let page = doc.page(at: index) else { continue }
            let rendered = image(of: page, scale: 2.5)
            let data = png ? rendered.pngData() : rendered.jpegData(compressionQuality: 0.9)
            let file = folder.appendingPathComponent("\(name)-\(index + 1).\(png ? "png" : "jpg")")
            if let data, (try? data.write(to: file)) != nil { output.append(file) }
        }
        return output
    }

    static func temporaryPDF(_ data: Data, name: String) -> URL? {
        let url = temporaryFolder().appendingPathComponent(name).appendingPathExtension("pdf")
        return (try? data.write(to: url)) != nil ? url : nil
    }

    // MARK: - Helpers

    private static func temporaryFolder() -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private static func downscaled(_ image: UIImage, maxPixel: CGFloat) -> UIImage {
        let pixels = CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
        let factor = min(1, maxPixel / max(pixels.width, pixels.height))
        let target = CGSize(width: floor(pixels.width * factor), height: floor(pixels.height * factor))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
    }

    /// A JPEG-backed CGImage is embedded as JPEG (DCT) in the PDF, which keeps files small.
    private static func jpegBacked(_ image: UIImage, quality: CGFloat) -> UIImage? {
        guard let data = image.jpegData(compressionQuality: quality),
              let provider = CGDataProvider(data: data as CFData),
              let cgImage = CGImage(jpegDataProviderSource: provider, decode: nil,
                                    shouldInterpolate: true, intent: .defaultIntent)
        else { return nil }
        return UIImage(cgImage: cgImage)
    }
}
