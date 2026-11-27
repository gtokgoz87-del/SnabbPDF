import SwiftUI
import PDFKit

struct ShareItem: Identifiable {
    let id = UUID()
    let items: [Any]
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

struct PDFKitView: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.backgroundColor = .secondarySystemBackground
        view.document = PDFDocument(url: url)
        return view
    }

    func updateUIView(_ view: PDFView, context: Context) {
        if view.document?.documentURL != url {
            view.document = PDFDocument(url: url)
        }
    }
}

struct FileRow: View {
    let file: PDFFile

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "doc.richtext.fill")
                .font(.title2)
                .foregroundStyle(.red)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: file.name).lineLimit(1)
                Text(verbatim: "\(file.date.formatted(date: .abbreviated, time: .shortened)) · \(file.sizeText)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct ToolTile: View {
    let title: LocalizedStringKey
    let icon: String
    let color: Color
    var locked = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundStyle(color)
                Spacer()
                if locked {
                    Image(systemName: "crown.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 88, alignment: .topLeading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
        .contentShape(RoundedRectangle(cornerRadius: 14))
    }
}

struct ActionLabel: View {
    let title: LocalizedStringKey
    let icon: String
    var locked = false

    var body: some View {
        VStack(spacing: 3) {
            Image(systemName: icon)
                .font(.title3)
                .overlay(alignment: .topTrailing) {
                    if locked {
                        Image(systemName: "crown.fill")
                            .font(.system(size: 8))
                            .foregroundStyle(.orange)
                            .offset(x: 8, y: -4)
                    }
                }
            Text(title).font(.caption2)
        }
    }
}

extension CompressionLevel {
    var titleKey: LocalizedStringKey {
        switch self {
        case .low: return "compress.level.low"
        case .medium: return "compress.level.medium"
        case .high, .extreme: return "compress.level.high"
        }
    }

    var detailKey: LocalizedStringKey {
        switch self {
        case .low: return "compress.level.low.detail"
        case .medium: return "compress.level.medium.detail"
        case .high, .extreme: return "compress.level.high.detail"
        }
    }
}
