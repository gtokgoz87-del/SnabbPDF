import UIKit

/// Only active when the app is launched with `-uiTestSeed` (screenshot UI tests).
/// Wipes local state and writes a few realistic sample documents.
enum UITestSupport {
    static var isActive: Bool { ProcessInfo.processInfo.arguments.contains("-uiTestSeed") }

    static func prepareIfNeeded() {
        guard isActive else { return }
        let fm = FileManager.default
        let folder = fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
        for url in (try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [] {
            try? fm.removeItem(at: url)
        }
        UserDefaults.standard.removeObject(forKey: "freeUsage")
        try? fm.removeItem(at: SignatureStorage.url)

        let names = sampleNames()
        let now = Date()
        write(contractPDF(title: names.contract, pages: 2), to: folder, name: names.contract, date: now)
        write(scannedPDF(), to: folder, name: names.medical, date: now.addingTimeInterval(-3_600 * 20))
        write(contractPDF(title: names.payslip, pages: 1), to: folder, name: names.payslip, date: now.addingTimeInterval(-3_600 * 70))
    }

    private static func sampleNames() -> (contract: String, medical: String, payslip: String) {
        let lang = Locale.preferredLanguages.first.map { String($0.prefix(2)) } ?? "en"
        switch lang {
        case "sv": return ("Hyresavtal", "Läkarintyg", "Lönespecifikation")
        case "tr": return ("Kira sözleşmesi", "Doktor raporu", "Maaş bordrosu")
        default: return ("Lease agreement", "Medical certificate", "Payslip")
        }
    }

    private static func write(_ data: Data, to folder: URL, name: String, date: Date) {
        let url = folder.appendingPathComponent(name).appendingPathExtension("pdf")
        try? data.write(to: url)
        try? FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: url.path)
    }

    /// A clean, vector "contract" with a title, text lines and a signature line.
    private static func contractPDF(title: String, pages: Int) -> Data {
        let size = PDFService.a4
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: size))
        return renderer.pdfData { context in
            for page in 0..<pages {
                context.beginPage()
                let titleFont = UIFont.systemFont(ofSize: 22, weight: .semibold)
                (title as NSString).draw(at: CGPoint(x: 60, y: 64),
                                         withAttributes: [.font: titleFont, .foregroundColor: UIColor.black])
                UIColor(white: 0.55, alpha: 1).setFill()
                UIRectFill(CGRect(x: 60, y: 100, width: 180, height: 6))

                var y: CGFloat = 140
                var seed: UInt32 = UInt32(page * 97 + 13)
                for line in 0..<26 {
                    seed = seed &* 1_103_515_245 &+ 12_345
                    let shortLine = line % 6 == 5
                    let width: CGFloat = shortLine ? 160 + CGFloat(seed % 120) : 420 + CGFloat(seed % 55)
                    UIColor(white: 0.78, alpha: 1).setFill()
                    UIRectFill(CGRect(x: 60, y: y, width: width, height: 6))
                    y += shortLine ? 30 : 18
                }
                if page == pages - 1 {
                    UIColor.black.setFill()
                    UIRectFill(CGRect(x: 320, y: 760, width: 210, height: 1))
                    UIColor(white: 0.6, alpha: 1).setFill()
                    UIRectFill(CGRect(x: 320, y: 768, width: 90, height: 5))
                }
            }
        }
    }

    /// A "scanned" page: a large noisy bitmap embedded losslessly, so compression has real work to do.
    private static func scannedPDF() -> Data {
        let width = 1654, height = 2339
        let bytesPerRow = width * 4
        var pixels = [UInt8](repeating: 0, count: bytesPerRow * height)
        var seed: UInt32 = 42
        for y in 0..<height {
            let shade = 238 - y * 14 / height
            for x in 0..<width {
                seed = seed &* 1_664_525 &+ 1_013_904_223
                let noise = Int(seed >> 27) - 16
                let value = UInt8(clamping: shade + noise - (x * 6 / width))
                let index = y * bytesPerRow + x * 4
                pixels[index] = value
                pixels[index + 1] = value
                pixels[index + 2] = UInt8(clamping: Int(value) - 6)
                pixels[index + 3] = 255
            }
        }

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8,
                                      bytesPerRow: bytesPerRow, space: colorSpace,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return Data() }

        context.setFillColor(UIColor(white: 0.18, alpha: 1).cgColor)
        context.fill(CGRect(x: 160, y: height - 260, width: 640, height: 44))
        var seedLine: UInt32 = 7
        var rowY = height - 380
        for line in 0..<40 {
            seedLine = seedLine &* 1_103_515_245 &+ 12_345
            let lineWidth = line % 7 == 6 ? 500 + Int(seedLine % 300) : 1150 + Int(seedLine % 180)
            context.setFillColor(UIColor(white: 0.35, alpha: 1).cgColor)
            context.fill(CGRect(x: 160, y: rowY, width: lineWidth, height: 16))
            rowY -= line % 7 == 6 ? 80 : 46
        }
        guard let cgImage = context.makeImage(),
              let png = UIImage(cgImage: cgImage).pngData(),
              let image = UIImage(data: png)
        else { return Data() }

        let size = PDFService.a4
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: size))
        return renderer.pdfData { context in
            context.beginPage()
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }
}
