import SwiftUI
import StoreKit
import TimeCore

/// Simple, honest Pro screen.
struct PaywallView: View {
    var highlightedFeature: ProFeature?

    @Environment(ProStore.self) private var store
    @Environment(\.purchase) private var purchase
    @Environment(\.dismiss) private var dismiss
    @State private var isPurchasing = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    header
                    if store.isPro {
                        Label("WhenTogether Pro is active. Thank you!", systemImage: "checkmark.seal.fill")
                            .font(.headline)
                            .foregroundStyle(Palette.working)
                    }
                    features
                    if !store.isPro { purchaseButtons }
                    footer
                }
                .padding(20)
            }
            .navigationTitle("WhenTogether Pro")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .task { await store.loadProducts() }
            .alert(
                Text(store.message ?? ""),
                isPresented: Binding(get: { store.message != nil }, set: { if !$0 { store.message = nil } })
            ) {
                Button("OK") { store.message = nil }
            }
        }
    }

    private var header: some View {
        VStack(spacing: 8) {
            Image(systemName: "globe.europe.africa.fill")
                .font(.system(size: 52))
                .foregroundStyle(Color.accentColor)
            Text("Plan across time zones without limits")
                .font(.title2.weight(.bold))
                .multilineTextAlignment(.center)
            Text("No ads, no tracking, no account. Your places sync through your own iCloud.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private var features: some View {
        VStack(alignment: .leading, spacing: 12) {
            FeatureRow(icon: "infinity", title: "Unlimited places", detail: "The free version is limited to 4.", highlighted: highlightedFeature == .unlimitedPlaces)
            FeatureRow(icon: "wand.and.stars", title: "Suggest a time", detail: "The 3 best slots for everyone, copied or added to your calendar.", highlighted: highlightedFeature == .slotSuggestions || highlightedFeature == .calendarEvents)
            FeatureRow(icon: "link", title: "Share links", detail: "Send your cities and a time; the link opens WhenTogether on that moment.", highlighted: highlightedFeature == .shareLinks)
            FeatureRow(icon: "rectangle.3.group", title: "Medium & large widgets", detail: "Who's at work right now, with buttons to move an hour forward or back.", highlighted: highlightedFeature == .largeWidgets || highlightedFeature == .interactiveWidgets)
            FeatureRow(icon: "person.3", title: "Groups (coming soon)", detail: "Save sets of places per team or family.", highlighted: highlightedFeature == .groups)
            Divider()
            Text("Always free: up to 4 places, the full timeline, overlap highlighting, the small and Lock Screen widgets, and copying times.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var purchaseButtons: some View {
        VStack(spacing: 12) {
            if store.products.isEmpty {
                if store.isLoadingProducts {
                    ProgressView()
                } else {
                    Button("Load prices") { Task { await store.loadProducts() } }
                }
            }
            if let lifetime = store.lifetime {
                Button {
                    buy(lifetime)
                } label: {
                    VStack(spacing: 2) {
                        Text("Lifetime — \(lifetime.displayPrice)")
                            .font(.headline)
                        Text("One-time purchase")
                            .font(.caption)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
            }
            if let yearly = store.yearly {
                Button {
                    buy(yearly)
                } label: {
                    VStack(spacing: 2) {
                        Text("Yearly — \(yearly.displayPrice)")
                            .font(.headline)
                        Text("Renews automatically, cancel anytime in Settings")
                            .font(.caption)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                }
                .buttonStyle(.bordered)
            }
        }
        .disabled(isPurchasing)
    }

    private var footer: some View {
        VStack(spacing: 12) {
            Button {
                Task { await store.restore() }
            } label: {
                if store.isRestoring { ProgressView() } else { Text("Restore Purchases") }
            }
            .disabled(store.isRestoring)

            HStack(spacing: 16) {
                Link("Terms of Use", destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                Link("Privacy", destination: URL(string: "https://whentogether.app/privacy")!)
            }
            .font(.footnote)
        }
    }

    private func buy(_ product: Product) {
        isPurchasing = true
        Task {
            defer { isPurchasing = false }
            do {
                let result = try await purchase(product)
                await store.handle(result)
            } catch {
                store.message = error.localizedDescription
            }
        }
    }
}

private struct FeatureRow: View {
    let icon: String
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    var highlighted = false

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(Color.accentColor)
                .frame(width: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .padding(highlighted ? 10 : 0)
        .background(highlighted ? Color.accentColor.opacity(0.12) : Color.clear, in: RoundedRectangle(cornerRadius: 12))
    }
}
