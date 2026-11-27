import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
import VisionKit

struct HomeView: View {
    @EnvironmentObject private var docs: DocumentStore
    @EnvironmentObject private var store: StoreManager

    @State private var showScanner = false
    @State private var showScannerUnsupported = false
    @State private var photoItems: [PhotosPickerItem] = []
    @State private var showImporter = false
    @State private var showMerge = false
    @State private var showPaywall = false
    @State private var busy = false

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LazyVGrid(columns: columns, spacing: 12) {
                        Button(action: startScan) {
                            ToolTile(title: "tool.scan", icon: "doc.viewfinder", color: .blue)
                        }
                        .accessibilityIdentifier("tool.scan")
                        PhotosPicker(selection: $photoItems, matching: .images) {
                            ToolTile(title: "tool.photos", icon: "photo.on.rectangle.angled", color: .green)
                        }
                        Button { showImporter = true } label: {
                            ToolTile(title: "tool.import", icon: "square.and.arrow.down", color: .orange)
                        }
                        Button {
                            if store.canUse(.merge) { showMerge = true } else { showPaywall = true }
                        } label: {
                            ToolTile(title: "tool.merge", icon: "doc.on.doc", color: .purple, locked: !store.isPro)
                        }
                        .accessibilityIdentifier("tool.merge")
                    }
                    .buttonStyle(.plain)
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))

                Section("home.documents") {
                    if docs.files.isEmpty {
                        Text("home.empty").foregroundStyle(.secondary)
                    }
                    ForEach(docs.files) { file in
                        NavigationLink(value: file) { FileRow(file: file) }
                            .accessibilityIdentifier("file.\(file.name)")
                    }
                    .onDelete { offsets in
                        offsets.map { docs.files[$0] }.forEach(docs.delete)
                    }
                }
            }
            .navigationTitle("app.name")
            .navigationDestination(for: PDFFile.self) { DocumentView(file: $0) }
            .toolbar {
                if !store.isPro {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { showPaywall = true } label: {
                            Label("pro.button", systemImage: "crown.fill")
                                .labelStyle(.titleAndIcon)
                        }
                        .tint(.orange)
                        .accessibilityIdentifier("pro.button")
                    }
                }
            }
            .refreshable { docs.reload() }
            .overlay {
                if busy {
                    ProgressView()
                        .controlSize(.large)
                        .padding(24)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
                }
            }
            .fullScreenCover(isPresented: $showScanner) {
                ScannerView { images in
                    showScanner = false
                    Task { await saveImages(images, prefix: String(localized: "name.scan")) }
                } onCancel: {
                    showScanner = false
                }
                .ignoresSafeArea()
            }
            .alert("scanner.unsupported", isPresented: $showScannerUnsupported) {
                Button("action.ok", role: .cancel) {}
            }
            .fileImporter(isPresented: $showImporter, allowedContentTypes: [.pdf], allowsMultipleSelection: true) { result in
                if case .success(let urls) = result { docs.importFiles(urls) }
            }
            .onChange(of: photoItems) { _, items in
                guard !items.isEmpty else { return }
                Task { await loadPhotos(items) }
            }
            .sheet(isPresented: $showMerge) { MergeView() }
            .sheet(isPresented: $showPaywall) { PaywallView() }
        }
    }

    private func startScan() {
        if VNDocumentCameraViewController.isSupported {
            showScanner = true
        } else {
            showScannerUnsupported = true
        }
    }

    private func loadPhotos(_ items: [PhotosPickerItem]) async {
        busy = true
        var images: [UIImage] = []
        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                images.append(image)
            }
        }
        photoItems = []
        busy = false
        await saveImages(images, prefix: String(localized: "name.photos"))
    }

    private func saveImages(_ images: [UIImage], prefix: String) async {
        guard !images.isEmpty else { return }
        busy = true
        let data = await Task.detached(priority: .userInitiated) {
            PDFService.pdfData(from: images)
        }.value
        docs.save(data, name: DocumentStore.timestampName(prefix))
        busy = false
    }
}
