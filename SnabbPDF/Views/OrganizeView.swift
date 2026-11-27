import SwiftUI
import PDFKit

struct PageItem: Identifiable {
    let id = UUID()
    let page: PDFPage
    var thumbnail: UIImage
}

/// Reorder (drag), delete, rotate and export single pages.
struct OrganizeView: View {
    let file: PDFFile
    var onSaved: () -> Void

    @EnvironmentObject private var docs: DocumentStore
    @Environment(\.dismiss) private var dismiss

    @State private var document: PDFDocument?   // keeps the source pages alive
    @State private var pages: [PageItem] = []
    @State private var changed = false
    @State private var share: ShareItem?

    var body: some View {
        List {
            Section {
                ForEach(Array(pages.enumerated()), id: \.element.id) { index, item in
                    HStack(spacing: 14) {
                        Image(uiImage: item.thumbnail)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 56, height: 72)
                            .background(Color.white)
                            .overlay(Rectangle().stroke(Color.secondary.opacity(0.3)))
                        Text("organize.page \(index + 1)")
                        Spacer()
                        Menu {
                            Button { rotate(item.id, by: -90) } label: {
                                Label("organize.rotateLeft", systemImage: "rotate.left")
                            }
                            Button { rotate(item.id, by: 90) } label: {
                                Label("organize.rotateRight", systemImage: "rotate.right")
                            }
                            Button { extract(item, number: index + 1) } label: {
                                Label("organize.extract", systemImage: "square.and.arrow.up")
                            }
                            Button(role: .destructive) {
                                pages.removeAll { $0.id == item.id }
                                changed = true
                            } label: {
                                Label("action.delete", systemImage: "trash")
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle").font(.title3)
                        }
                    }
                }
                .onMove { source, destination in
                    pages.move(fromOffsets: source, toOffset: destination)
                    changed = true
                }
                .onDelete { offsets in
                    pages.remove(atOffsets: offsets)
                    changed = true
                }
            } footer: {
                Text("organize.hint")
            }
        }
        .navigationTitle("organize.title")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { EditButton() }
            ToolbarItem(placement: .topBarTrailing) {
                Button("action.save", action: save)
                    .bold()
                    .disabled(!changed || pages.isEmpty)
            }
        }
        .sheet(item: $share) { ShareSheet(items: $0.items) }
        .onAppear(perform: load)
    }

    private func load() {
        guard document == nil, let doc = PDFDocument(url: file.url) else { return }
        document = doc
        pages = (0..<doc.pageCount).compactMap { index in
            guard let page = doc.page(at: index) else { return nil }
            return PageItem(page: page, thumbnail: Self.thumbnail(page))
        }
    }

    private func rotate(_ id: UUID, by degrees: Int) {
        guard let index = pages.firstIndex(where: { $0.id == id }) else { return }
        let page = pages[index].page
        page.rotation = ((page.rotation + degrees) % 360 + 360) % 360
        pages[index].thumbnail = Self.thumbnail(page)
        changed = true
    }

    private func extract(_ item: PageItem, number: Int) {
        guard let data = PDFService.document(from: [item.page]),
              let url = PDFService.temporaryPDF(data, name: "\(file.name) - \(number)")
        else { return }
        share = ShareItem(items: [url])
    }

    private func save() {
        guard let data = PDFService.document(from: pages.map(\.page)) else { return }
        if docs.overwrite(file, with: data) {
            onSaved()
            dismiss()
        }
    }

    private static func thumbnail(_ page: PDFPage) -> UIImage {
        page.thumbnail(of: CGSize(width: 112, height: 144), for: .cropBox)
    }
}
