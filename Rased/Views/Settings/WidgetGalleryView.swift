import SwiftUI
import WidgetKit

/// Shows what the widgets look like, plus how to add them.
struct WidgetGalleryView: View {
    @Environment(Store.self) private var store

    var body: some View {
        let snap = WidgetBridge.snapshot(store)
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(T("اضغط مطولاً على الشاشة الرئيسية ← (+) ← ابحث عن «Rased». وللقفل: اضغط مطولاً على شاشة القفل ← تخصيص ← الودجت.",
                       "Long-press the Home Screen → (+) → search “Rased”. For the Lock Screen: long-press it → Customize → Widgets."))
                    .font(.subheadline).foregroundStyle(Theme.muted)

                HStack(spacing: 14) {
                    preview(.systemSmall, snap).frame(width: 158, height: 158)
                    VStack(spacing: 12) {
                        preview(.accessoryCircular, snap).frame(width: 72, height: 72)
                            .background(Color.black.opacity(0.85), in: Circle())
                            .foregroundStyle(.white)
                            .environment(\.colorScheme, .dark)
                    }
                    .frame(maxWidth: .infinity)
                }
                preview(.systemMedium, snap).frame(height: 158)
                preview(.accessoryRectangular, snap)
                    .padding(12)
                    .frame(width: 200, height: 86, alignment: .leading)
                    .background(Color.black.opacity(0.85), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .foregroundStyle(.white)
                    .environment(\.colorScheme, .dark)
            }
            .padding(16)
        }
        .screenBackground()
        .navigationTitle(T("الودجت", "Widgets"))
    }

    @ViewBuilder
    func preview(_ family: WidgetFamily, _ snap: WidgetSnapshot) -> some View {
        if family == .systemSmall || family == .systemMedium {
            RasedWidgetView(snapshot: snap, date: Date(), family: family)
                .padding(16)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .background(WidgetHeroBackground())
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        } else {
            RasedWidgetView(snapshot: snap, date: Date(), family: family)
        }
    }
}
