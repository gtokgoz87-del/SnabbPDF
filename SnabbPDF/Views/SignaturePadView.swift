import SwiftUI
import PencilKit

/// The last signature is stored locally (file-protected) so it can be reused.
enum SignatureStorage {
    static var url: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("signature.png")
    }

    static func load() -> UIImage? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }

    static func save(_ image: UIImage) {
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? image.pngData()?.write(to: url, options: [.atomic, .completeFileProtection])
    }
}

struct SignaturePadView: View {
    var onDone: (UIImage) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var canvas = PKCanvasView()
    @State private var saved = SignatureStorage.load()
    @State private var isEmpty = true

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                if let saved {
                    Button {
                        onDone(saved)
                        dismiss()
                    } label: {
                        HStack {
                            Image(uiImage: saved)
                                .resizable()
                                .scaledToFit()
                                .frame(height: 48)
                                .padding(6)
                                .background(Color.white, in: RoundedRectangle(cornerRadius: 8))
                            Text("sign.useSaved")
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(.secondary)
                        }
                        .padding()
                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                }

                Text("sign.drawHere")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                SignatureCanvas(canvas: canvas, isEmpty: $isEmpty)
                    .accessibilityIdentifier("sign.canvas")
                    .frame(height: 220)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.secondary.opacity(0.3)))

                Button("sign.clear", role: .destructive) {
                    canvas.drawing = PKDrawing()
                    isEmpty = true
                }

                Spacer()
            }
            .padding()
            .background(Color(.systemGroupedBackground))
            .navigationTitle("sign.title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("action.cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("action.done", action: finish)
                        .disabled(isEmpty)
                        .accessibilityIdentifier("sign.done")
                }
            }
        }
    }

    private func finish() {
        let drawing = canvas.drawing
        var image = UIImage()
        // Render in light mode so the ink stays black even when the phone is in dark mode.
        UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
            image = drawing.image(from: drawing.bounds.insetBy(dx: -8, dy: -8), scale: 3)
        }
        SignatureStorage.save(image)
        onDone(image)
        dismiss()
    }
}

struct SignatureCanvas: UIViewRepresentable {
    let canvas: PKCanvasView
    @Binding var isEmpty: Bool

    func makeUIView(context: Context) -> PKCanvasView {
        canvas.drawingPolicy = .anyInput
        canvas.tool = PKInkingTool(.pen, color: .black, width: 4)
        canvas.backgroundColor = .white
        canvas.isOpaque = true
        canvas.overrideUserInterfaceStyle = .light
        canvas.delegate = context.coordinator
        return canvas
    }

    func updateUIView(_ view: PKCanvasView, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(isEmpty: $isEmpty) }

    final class Coordinator: NSObject, PKCanvasViewDelegate {
        var isEmpty: Binding<Bool>

        init(isEmpty: Binding<Bool>) { self.isEmpty = isEmpty }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            isEmpty.wrappedValue = canvasView.drawing.strokes.isEmpty
        }
    }
}
