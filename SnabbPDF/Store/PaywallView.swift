import SwiftUI
import StoreKit

struct PaywallView: View {
    @EnvironmentObject private var store: StoreManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    Image(systemName: "crown.fill")
                        .font(.system(size: 52))
                        .foregroundStyle(.orange)
                        .padding(.top, 8)

                    VStack(spacing: 6) {
                        Text("pro.title").font(.largeTitle.bold())
                        Text("pro.subtitle")
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }

                    VStack(alignment: .leading, spacing: 14) {
                        feature("arrow.down.doc", "pro.feature.compress")
                        feature("signature", "pro.feature.sign")
                        feature("doc.on.doc", "pro.feature.merge")
                        feature("photo.on.rectangle", "pro.feature.images")
                        feature("lock.shield", "pro.feature.privacy")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))

                    if store.products.isEmpty {
                        ProgressView("pro.loading")
                    } else {
                        ForEach(store.products, id: \.id) { product in
                            productButton(product)
                        }
                    }

                    Button("pro.restore") { Task { await store.restore() } }
                        .font(.footnote)

                    HStack(spacing: 16) {
                        Link("pro.terms", destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                        Link("pro.privacy", destination: URL(string: "https://example.com/privacy")!)
                    }
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                }
                .padding()
                .padding(.bottom, 24)
            }
            .background(Color(.systemGroupedBackground))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityIdentifier("paywall.close")
                }
            }
            .disabled(store.purchaseInFlight)
            .onChange(of: store.isPro) { _, unlocked in
                if unlocked { dismiss() }
            }
        }
    }

    private func feature(_ icon: String, _ key: LocalizedStringKey) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .frame(width: 28)
                .foregroundStyle(Color.accentColor)
            Text(key)
        }
    }

    private func productButton(_ product: Product) -> some View {
        let lifetime = product.id == StoreManager.lifetimeID
        let title: LocalizedStringKey = lifetime ? "pro.lifetime" : "pro.monthly"
        let detail: LocalizedStringKey = lifetime ? "pro.lifetime.desc" : "pro.monthly.desc"

        return Button {
            Task { await store.purchase(product) }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline)
                    Text(detail).font(.caption).opacity(0.85)
                }
                Spacer()
                Text(verbatim: product.displayPrice).font(.headline)
            }
            .padding()
            .frame(maxWidth: .infinity)
            .foregroundStyle(lifetime ? Color.white : Color.primary)
            .background(lifetime ? Color.accentColor : Color(.secondarySystemGroupedBackground),
                        in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .overlay(alignment: .topTrailing) {
            if lifetime {
                Text("pro.bestValue")
                    .font(.caption2.bold())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.orange, in: Capsule())
                    .foregroundStyle(.white)
                    .offset(x: -12, y: -10)
            }
        }
    }
}
