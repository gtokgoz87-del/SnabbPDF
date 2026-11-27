import SwiftUI

struct MergeView: View {
    @EnvironmentObject private var docs: DocumentStore
    @EnvironmentObject private var store: StoreManager
    @Environment(\.dismiss) private var dismiss

    @State private var selected: [PDFFile] = []
    @State private var working = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(docs.files) { file in
                        Button { toggle(file) } label: {
                            HStack {
                                FileRow(file: file)
                                Spacer()
                                if let index = selected.firstIndex(of: file) {
                                    Text(verbatim: "\(index + 1)")
                                        .font(.subheadline.bold())
                                        .foregroundStyle(.white)
                                        .frame(width: 26, height: 26)
                                        .background(Color.accentColor, in: Circle())
                                } else {
                                    Image(systemName: "circle")
                                        .font(.title3)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("merge.row")
                    }
                } header: {
                    Text("merge.hint").textCase(nil)
                }
            }
            .navigationTitle("merge.title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("action.cancel") { dismiss() }
                        .accessibilityIdentifier("merge.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("merge.action", action: merge)
                        .disabled(selected.count < 2 || working)
                }
            }
        }
    }

    private func toggle(_ file: PDFFile) {
        if let index = selected.firstIndex(of: file) {
            selected.remove(at: index)
        } else {
            selected.append(file)
        }
    }

    private func merge() {
        working = true
        let urls = selected.map(\.url)
        Task {
            let data = await Task.detached(priority: .userInitiated) { PDFService.merge(urls) }.value
            working = false
            guard let data else { return }
            docs.save(data, name: DocumentStore.timestampName(String(localized: "name.merged")))
            store.consume(.merge)
            dismiss()
        }
    }
}
