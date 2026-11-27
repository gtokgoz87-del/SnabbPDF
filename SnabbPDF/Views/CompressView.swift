import SwiftUI

enum TargetSize: Int, CaseIterable, Identifiable {
    case none = 0, mb1 = 1, mb2 = 2, mb5 = 5
    var id: Int { rawValue }
    /// Small safety margin under the limit, because portals count MB differently.
    var bytes: Int { rawValue * 1_000_000 - 30_000 }
}

struct CompressView: View {
    let file: PDFFile

    @EnvironmentObject private var docs: DocumentStore
    @EnvironmentObject private var store: StoreManager
    @Environment(\.dismiss) private var dismiss

    @State private var level: CompressionLevel = .medium
    @State private var target: TargetSize = .mb2
    @State private var working = false
    @State private var outcome: Outcome?

    enum Outcome {
        case saved(PDFFile, reducedPercent: Int, reachedTarget: Bool)
        case alreadySmall
        case notSmaller
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("compress.original", value: file.sizeText)
                }

                Section {
                    Picker("compress.target", selection: $target) {
                        Text("compress.target.none").tag(TargetSize.none)
                        ForEach([TargetSize.mb1, .mb2, .mb5]) { size in
                            Text(verbatim: "< \(size.rawValue) MB").tag(size)
                        }
                    }
                } footer: {
                    Text("compress.targetFooter")
                }

                if target == .none {
                    Section("compress.level") {
                        Picker("compress.level", selection: $level) {
                            ForEach([CompressionLevel.low, .medium, .high]) { option in
                                VStack(alignment: .leading) {
                                    Text(option.titleKey)
                                    Text(option.detailKey).font(.caption).foregroundStyle(.secondary)
                                }
                                .tag(option)
                            }
                        }
                        .pickerStyle(.inline)
                        .labelsHidden()
                    }
                }

                Section {
                    Button(action: run) {
                        HStack {
                            Spacer()
                            if working { ProgressView() } else { Text("compress.start").bold() }
                            Spacer()
                        }
                    }
                    .disabled(working)
                    .accessibilityIdentifier("compress.start")
                }

                if let outcome {
                    Section("compress.result") { resultContent(outcome) }
                }
            }
            .navigationTitle("compress.title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("action.done") { dismiss() }
                        .accessibilityIdentifier("compress.done")
                }
            }
        }
    }

    @ViewBuilder
    private func resultContent(_ outcome: Outcome) -> some View {
        switch outcome {
        case .saved(let newFile, let percent, let reached):
            LabeledContent("compress.newSize", value: newFile.sizeText)
            Text("compress.reduced \(percent)")
                .foregroundStyle(.green)
                .accessibilityIdentifier("compress.result")
            if !reached {
                Text("compress.couldNotReach").foregroundStyle(.orange)
            }
            ShareLink(item: newFile.url) {
                Label("action.share", systemImage: "square.and.arrow.up")
            }
        case .alreadySmall:
            Text("compress.alreadySmall")
            ShareLink(item: file.url) {
                Label("action.share", systemImage: "square.and.arrow.up")
            }
        case .notSmaller:
            Text("compress.notSmaller")
        }
    }

    private func run() {
        let original = Int(file.size)
        if target != .none, original <= target.bytes {
            outcome = .alreadySmall
            return
        }

        working = true
        outcome = nil
        let url = file.url
        let target = target
        let level = level

        Task {
            let data: Data? = await Task.detached(priority: .userInitiated) { () -> Data? in
                target == .none
                    ? PDFService.compress(url, level: level)
                    : PDFService.compress(url, toFit: target.bytes)
            }.value
            working = false

            guard let data, data.count < original else {
                outcome = .notSmaller
                return
            }
            let name = "\(file.name) (\(String(localized: "suffix.compressed")))"
            guard let saved = docs.save(data, name: name) else { return }
            store.consume(.compress)
            let percent = Int((1 - Double(data.count) / Double(max(original, 1))) * 100)
            let reached = target == .none || data.count <= target.bytes
            outcome = .saved(saved, reducedPercent: percent, reachedTarget: reached)
        }
    }
}
