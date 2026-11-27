import Foundation

struct PDFFile: Identifiable, Hashable {
    let url: URL
    let date: Date
    let size: Int64

    var id: URL { url }
    var name: String { url.deletingPathExtension().lastPathComponent }
    var sizeText: String { ByteCountFormatter.string(fromByteCount: size, countStyle: .file) }
}

/// Keeps all PDFs in the app's Documents folder (also visible in the Files app).
@MainActor
final class DocumentStore: ObservableObject {
    @Published private(set) var files: [PDFFile] = []
    let folder: URL

    init() {
        folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        reload()
    }

    func reload() {
        let keys: [URLResourceKey] = [.contentModificationDateKey, .fileSizeKey]
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles])) ?? []
        files = urls
            .filter { $0.pathExtension.lowercased() == "pdf" }
            .map { url in
                let values = try? url.resourceValues(forKeys: Set(keys))
                return PDFFile(url: url,
                               date: values?.contentModificationDate ?? .distantPast,
                               size: Int64(values?.fileSize ?? 0))
            }
            .sorted { $0.date > $1.date }
    }

    @discardableResult
    func save(_ data: Data, name: String) -> PDFFile? {
        let url = uniqueURL(for: name)
        do { try data.write(to: url, options: .atomic) } catch { return nil }
        reload()
        return files.first { $0.url == url }
    }

    @discardableResult
    func overwrite(_ file: PDFFile, with data: Data) -> Bool {
        do {
            try data.write(to: file.url, options: .atomic)
            reload()
            return true
        } catch {
            return false
        }
    }

    func importFiles(_ urls: [URL]) {
        for source in urls {
            let scoped = source.startAccessingSecurityScopedResource()
            defer { if scoped { source.stopAccessingSecurityScopedResource() } }
            let destination = uniqueURL(for: source.deletingPathExtension().lastPathComponent)
            try? FileManager.default.copyItem(at: source, to: destination)
        }
        reload()
    }

    func delete(_ file: PDFFile) {
        try? FileManager.default.removeItem(at: file.url)
        reload()
    }

    static func timestampName(_ prefix: String) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH.mm"
        return "\(prefix) \(formatter.string(from: Date()))"
    }

    private func uniqueURL(for name: String) -> URL {
        let cleaned = name
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: ".")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let base = cleaned.isEmpty ? "Document" : cleaned
        var url = folder.appendingPathComponent(base).appendingPathExtension("pdf")
        var counter = 2
        while FileManager.default.fileExists(atPath: url.path) {
            url = folder.appendingPathComponent("\(base) \(counter)").appendingPathExtension("pdf")
            counter += 1
        }
        return url
    }
}
