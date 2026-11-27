import SwiftUI
import PDFKit

/// Sign & annotate: place a signature, text or highlight on any page, then burn it into a new PDF.
struct EditorView: View {
    let file: PDFFile

    @EnvironmentObject private var docs: DocumentStore
    @EnvironmentObject private var store: StoreManager
    @Environment(\.dismiss) private var dismiss

    @State private var document: PDFDocument?
    @State private var pageIndex = 0
    @State private var pageImage: UIImage?
    @State private var overlays: [Overlay] = []
    @State private var selectedID: UUID?
    @State private var highlightMode = false
    @State private var draft: CGRect?
    @State private var showSignaturePad = false
    @State private var showTextPrompt = false
    @State private var textInput = ""

    private var pageCount: Int { document?.pageCount ?? 1 }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                canvas
                pager
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("editor.title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("action.cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("action.save", action: save)
                        .bold()
                        .disabled(overlays.isEmpty)
                        .accessibilityIdentifier("editor.save")
                }
                ToolbarItemGroup(placement: .bottomBar) {
                    Button {
                        highlightMode = false
                        showSignaturePad = true
                    } label: {
                        ActionLabel(title: "editor.signature", icon: "signature")
                    }
                    .accessibilityIdentifier("editor.signature")
                    Spacer()
                    Button {
                        highlightMode = false
                        textInput = ""
                        showTextPrompt = true
                    } label: {
                        ActionLabel(title: "editor.text", icon: "textformat")
                    }
                    .accessibilityIdentifier("editor.text")
                    Spacer()
                    Button {
                        highlightMode.toggle()
                        selectedID = nil
                    } label: {
                        ActionLabel(title: "editor.highlight", icon: "highlighter")
                            .foregroundStyle(highlightMode ? Color.orange : Color.accentColor)
                    }
                    .accessibilityIdentifier("editor.highlight")
                }
            }
            .sheet(isPresented: $showSignaturePad) {
                SignaturePadView { addSignature($0) }
            }
            .alert("editor.textPrompt", isPresented: $showTextPrompt) {
                TextField("editor.textPlaceholder", text: $textInput)
                Button("action.cancel", role: .cancel) {}
                Button("editor.add") { addText(textInput) }
            }
            .onAppear(perform: load)
            .onChange(of: pageIndex) { _, _ in
                selectedID = nil
                renderPage()
            }
        }
    }

    // MARK: Canvas

    private var canvas: some View {
        GeometryReader { geo in
            if let image = pageImage {
                let fitted = Self.fit(image.size, in: CGSize(width: geo.size.width - 24, height: geo.size.height - 24))
                ZStack(alignment: .topLeading) {
                    Image(uiImage: image)
                        .resizable()
                        .frame(width: fitted.width, height: fitted.height)
                        .shadow(color: .black.opacity(0.15), radius: 4)
                        .onTapGesture { selectedID = nil }

                    ForEach(overlays.filter { $0.pageIndex == pageIndex }) { overlay in
                        OverlayItemView(
                            overlay: overlay,
                            canvas: fitted,
                            isSelected: selectedID == overlay.id,
                            onChange: { rect in update(overlay.id, rect: rect) },
                            onSelect: { selectedID = overlay.id },
                            onDelete: { overlays.removeAll { $0.id == overlay.id } }
                        )
                    }

                    if highlightMode { highlightLayer(size: fitted) }
                }
                .frame(width: fitted.width, height: fitted.height)
                .position(x: geo.size.width / 2, y: geo.size.height / 2)
            } else {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private func highlightLayer(size: CGSize) -> some View {
        ZStack(alignment: .topLeading) {
            Color.white.opacity(0.001)
            if let draft, !draft.isNull {
                Rectangle()
                    .fill(Color.yellow.opacity(0.4))
                    .frame(width: draft.width, height: draft.height)
                    .offset(x: draft.minX, y: draft.minY)
            }
        }
        .frame(width: size.width, height: size.height)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 4)
                .onChanged { value in
                    let rect = CGRect(x: min(value.startLocation.x, value.location.x),
                                      y: min(value.startLocation.y, value.location.y),
                                      width: abs(value.location.x - value.startLocation.x),
                                      height: abs(value.location.y - value.startLocation.y))
                    draft = rect.intersection(CGRect(origin: .zero, size: size))
                }
                .onEnded { _ in
                    if let draft, !draft.isNull, draft.width > 6, draft.height > 4 {
                        overlays.append(Overlay(
                            pageIndex: pageIndex,
                            kind: .highlight,
                            rect: CGRect(x: draft.minX / size.width, y: draft.minY / size.height,
                                         width: draft.width / size.width, height: draft.height / size.height)))
                    }
                    draft = nil
                }
        )
    }

    private var pager: some View {
        HStack {
            Button { pageIndex -= 1 } label: { Image(systemName: "chevron.left") }
                .disabled(pageIndex == 0)
            Spacer()
            Text("editor.pageOf \(pageIndex + 1) \(pageCount)")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Spacer()
            Button { pageIndex += 1 } label: { Image(systemName: "chevron.right") }
                .disabled(pageIndex >= pageCount - 1)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 8)
    }

    // MARK: Actions

    private func load() {
        guard document == nil else { return }
        document = PDFDocument(url: file.url)
        renderPage()
    }

    private func renderPage() {
        guard let page = document?.page(at: pageIndex) else { return }
        pageImage = PDFService.image(of: page, scale: 2)
    }

    private var pageSize: CGSize {
        guard let page = document?.page(at: pageIndex) else { return PDFService.a4 }
        return PDFService.displaySize(of: page)
    }

    private func update(_ id: UUID, rect: CGRect) {
        guard let index = overlays.firstIndex(where: { $0.id == id }) else { return }
        overlays[index].rect = rect
    }

    private func addSignature(_ image: UIImage) {
        let size = pageSize
        let width: CGFloat = 0.35
        let height = width * size.width * image.size.height / max(image.size.width, 1) / size.height
        let overlay = Overlay(pageIndex: pageIndex, kind: .image(image),
                              rect: CGRect(x: 0.5 - width / 2, y: 0.5 - height / 2, width: width, height: height))
        overlays.append(overlay)
        selectedID = overlay.id
    }

    private func addText(_ input: String) {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        let size = pageSize
        let fontSize: CGFloat = 14
        let textWidth = (text as NSString).size(withAttributes: [.font: UIFont.systemFont(ofSize: fontSize)]).width + 4
        let width = textWidth / size.width
        let height = (fontSize / PDFService.textRatio) / size.height
        let overlay = Overlay(pageIndex: pageIndex, kind: .text(text),
                              rect: CGRect(x: max(0.02, 0.5 - width / 2), y: 0.72, width: width, height: height))
        overlays.append(overlay)
        selectedID = overlay.id
    }

    private func save() {
        guard let document else { return }
        let data = PDFService.flatten(document, overlays: overlays)
        docs.save(data, name: "\(file.name) (\(String(localized: "suffix.signed")))")
        store.consume(.sign)
        dismiss()
    }

    static func fit(_ size: CGSize, in box: CGSize) -> CGSize {
        guard size.width > 0, size.height > 0, box.width > 0, box.height > 0 else { return .zero }
        let scale = min(box.width / size.width, box.height / size.height)
        return CGSize(width: size.width * scale, height: size.height * scale)
    }
}

// MARK: - Movable / resizable overlay

struct OverlayItemView: View {
    let overlay: Overlay
    let canvas: CGSize
    let isSelected: Bool
    var onChange: (CGRect) -> Void
    var onSelect: () -> Void
    var onDelete: () -> Void

    @State private var drag: CGSize = .zero
    @State private var resize: CGSize = .zero

    private var baseFrame: CGRect {
        CGRect(x: overlay.rect.minX * canvas.width, y: overlay.rect.minY * canvas.height,
               width: overlay.rect.width * canvas.width, height: overlay.rect.height * canvas.height)
    }

    private var liveSize: CGSize {
        let base = baseFrame
        let width = max(16, base.width + resize.width)
        let height = overlay.keepsAspect
            ? width * base.height / max(base.width, 1)
            : max(8, base.height + resize.height)
        return CGSize(width: width, height: height)
    }

    var body: some View {
        let base = baseFrame
        let size = liveSize

        content(size)
            .frame(width: size.width, height: size.height)
            .contentShape(Rectangle())
            .overlay {
                if isSelected {
                    Rectangle().stroke(Color.accentColor, style: StrokeStyle(lineWidth: 1.5, dash: [5, 3]))
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if isSelected {
                    Circle()
                        .fill(Color.accentColor)
                        .frame(width: 24, height: 24)
                        .overlay(
                            Image(systemName: "arrow.up.left.and.arrow.down.right")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(.white))
                        .offset(x: 12, y: 12)
                        .gesture(
                            DragGesture()
                                .onChanged { resize = $0.translation }
                                .onEnded { _ in
                                    commit()
                                    resize = .zero
                                })
                }
            }
            .overlay(alignment: .topLeading) {
                if isSelected {
                    Button(action: onDelete) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title3)
                            .symbolRenderingMode(.palette)
                            .foregroundStyle(.white, .red)
                    }
                    .offset(x: -12, y: -12)
                }
            }
            .onTapGesture(perform: onSelect)
            .gesture(
                DragGesture()
                    .onChanged { value in
                        drag = value.translation
                        if !isSelected { onSelect() }
                    }
                    .onEnded { _ in
                        commit()
                        drag = .zero
                    })
            .position(x: base.minX + drag.width + size.width / 2,
                      y: base.minY + drag.height + size.height / 2)
    }

    @ViewBuilder
    private func content(_ size: CGSize) -> some View {
        switch overlay.kind {
        case .image(let image):
            Image(uiImage: image).resizable()
        case .text(let text):
            Text(verbatim: text)
                .font(.system(size: size.height * PDFService.textRatio))
                .foregroundStyle(.black)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(maxWidth: .infinity, alignment: .leading)
        case .highlight:
            Rectangle().fill(Color.yellow.opacity(0.4))
        }
    }

    private func commit() {
        let base = baseFrame
        let size = liveSize
        let x = base.minX + drag.width
        let y = base.minY + drag.height
        onChange(CGRect(x: x / canvas.width, y: y / canvas.height,
                        width: size.width / canvas.width, height: size.height / canvas.height))
    }
}
