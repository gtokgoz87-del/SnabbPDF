import SwiftUI

struct DocumentView: View {
    let file: PDFFile

    @EnvironmentObject private var docs: DocumentStore
    @EnvironmentObject private var store: StoreManager

    @State private var reloadToken = UUID()
    @State private var showOrganize = false
    @State private var showEditor = false
    @State private var showCompress = false
    @State private var showImageFormat = false
    @State private var showPaywall = false
    @State private var share: ShareItem?
    @State private var working = false

    var body: some View {
        PDFKitView(url: file.url)
            .id(reloadToken)
            .ignoresSafeArea(edges: .bottom)
            .navigationTitle(Text(verbatim: file.name))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: file.url)
                }
                ToolbarItemGroup(placement: .bottomBar) {
                    Button { showOrganize = true } label: {
                        ActionLabel(title: "action.organize", icon: "rectangle.grid.1x2")
                    }
                    .accessibilityIdentifier("action.organize")
                    Spacer()
                    Button { gated(.sign) { showEditor = true } } label: {
                        ActionLabel(title: "action.sign", icon: "signature", locked: !store.isPro)
                    }
                    .accessibilityIdentifier("action.sign")
                    Spacer()
                    Button { gated(.compress) { showCompress = true } } label: {
                        ActionLabel(title: "action.compress", icon: "arrow.down.doc", locked: !store.isPro)
                    }
                    .accessibilityIdentifier("action.compress")
                    Spacer()
                    Button { gated(.toImages) { showImageFormat = true } } label: {
                        ActionLabel(title: "action.toImages", icon: "photo.on.rectangle", locked: !store.isPro)
                    }
                    .accessibilityIdentifier("action.toImages")
                }
            }
            .overlay {
                if working {
                    ProgressView()
                        .controlSize(.large)
                        .padding(24)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
                }
            }
            .navigationDestination(isPresented: $showOrganize) {
                OrganizeView(file: file) { reloadToken = UUID() }
            }
            .fullScreenCover(isPresented: $showEditor) { EditorView(file: file) }
            .sheet(isPresented: $showCompress) { CompressView(file: file) }
            .sheet(isPresented: $showPaywall) { PaywallView() }
            .sheet(item: $share) { ShareSheet(items: $0.items) }
            .confirmationDialog("export.format", isPresented: $showImageFormat, titleVisibility: .visible) {
                Button("export.jpg") { exportImages(png: false) }
                Button("export.png") { exportImages(png: true) }
            }
    }

    private func gated(_ feature: ProFeature, _ action: () -> Void) {
        if store.canUse(feature) { action() } else { showPaywall = true }
    }

    private func exportImages(png: Bool) {
        working = true
        let url = file.url
        let name = file.name
        Task {
            let urls = await Task.detached(priority: .userInitiated) {
                PDFService.exportImages(url, png: png, name: name)
            }.value
            working = false
            guard !urls.isEmpty else { return }
            store.consume(.toImages)
            share = ShareItem(items: urls)
        }
    }
}
