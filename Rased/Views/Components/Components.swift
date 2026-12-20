import SwiftUI

// MARK: - Containers

struct CardBox<Content: View>: View {
    var padding: CGFloat = 16
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Theme.stroke, lineWidth: 1))
    }
}

struct SectionTitle: View {
    let title: String
    var subtitle: String? = nil
    var action: String? = nil
    var onAction: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.title3.weight(.bold))
                if let subtitle { Text(subtitle).font(.footnote).foregroundStyle(Theme.muted) }
            }
            Spacer()
            if let action, let onAction {
                Button(action: onAction) {
                    HStack(spacing: 3) {
                        Text(action)
                        Image(systemName: "chevron.forward").font(.caption2.weight(.bold))
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.brand)
                }
            }
        }
        .padding(.horizontal, 4)
    }
}

// MARK: - Money

struct Money: View {
    @Environment(Store.self) private var store
    let value: Double
    var font: Font = .body.weight(.semibold)
    var color: Color = .primary
    var sign = false
    var decimals: Int? = nil

    var body: some View {
        Text(store.settings.hideAmounts ? "••••" : Fmt.money(value, decimals: decimals, sign: sign))
            .font(font)
            .monospacedDigit()
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }
}

/// Big number with a small currency label.
struct BigMoney: View {
    @Environment(Store.self) private var store
    let value: Double
    var size: CGFloat = 44
    var color: Color = .primary

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            if store.settings.hideAmounts {
                Text("••••").font(Theme.money(size))
            } else {
                Text((value < 0 ? "−" : "") + Fmt.number(value, decimals: abs(value) >= 10 ? 0 : nil))
                    .font(Theme.money(size))
                    .monospacedDigit()
                Text(Fmt.currency).font(.system(size: size * 0.34, weight: .semibold, design: .rounded)).opacity(0.75)
            }
        }
        .foregroundStyle(color)
        .lineLimit(1)
        .minimumScaleFactor(0.5)
    }
}

// MARK: - Shapes and indicators

struct Ring: View {
    var progress: Double
    var lineWidth: CGFloat = 12
    var colors: [Color] = [Theme.brand, Theme.brand]
    var track: Color = Theme.card2

    var body: some View {
        ZStack {
            Circle().stroke(track, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.001, min(1, progress)))
                .stroke(AngularGradient(colors: colors, center: .center, startAngle: .degrees(0), endAngle: .degrees(360 * max(0.05, min(1, progress)))),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
    }
}

struct Bar: View {
    var value: Double
    var color: Color = Theme.brand
    var height: CGFloat = 8
    var marker: Double? = nil

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.card2)
                if value > 0.001 {
                    Capsule().fill(value > 1 ? Theme.spend : color)
                        .frame(width: max(height, geo.size.width * min(1, max(0, value))))
                }
                if let marker {
                    Rectangle().fill(Color.primary.opacity(0.55))
                        .frame(width: 2, height: height + 6)
                        .offset(x: geo.size.width * min(1, max(0, marker)) - 1)
                }
            }
        }
        .frame(height: height)
    }
}

struct CategoryIcon: View {
    let category: Category
    var size: CGFloat = 40

    var body: some View {
        let c = Color(hex: category.colorHex)
        RoundedRectangle(cornerRadius: size * 0.32, style: .continuous)
            .fill(c.opacity(0.16))
            .frame(width: size, height: size)
            .overlay(Image(systemName: category.symbol).font(.system(size: size * 0.44, weight: .semibold)).foregroundStyle(c))
    }
}

struct SymbolBadge: View {
    let symbol: String
    var color: Color = Theme.brand
    var size: CGFloat = 36

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.32, style: .continuous)
            .fill(color.opacity(0.15))
            .frame(width: size, height: size)
            .overlay(Image(systemName: symbol).font(.system(size: size * 0.45, weight: .semibold)).foregroundStyle(color))
    }
}

struct Pill: View {
    let text: String
    var symbol: String? = nil
    var color: Color = Theme.brand
    var filled = false

    var body: some View {
        HStack(spacing: 4) {
            if let symbol { Image(systemName: symbol).font(.caption2.weight(.bold)) }
            Text(text).font(.caption.weight(.semibold))
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .foregroundStyle(filled ? Color.white : color)
        .background(filled ? color : color.opacity(0.14), in: Capsule())
    }
}

struct EmptyState: View {
    let symbol: String
    let title: String
    var subtitle: String? = nil

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: symbol).font(.system(size: 34, weight: .semibold)).foregroundStyle(Theme.brand)
            Text(title).font(.headline)
            if let subtitle {
                Text(subtitle).font(.subheadline).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .padding(.horizontal, 20)
    }
}

// MARK: - Transaction row

struct TxRow: View {
    @Environment(Store.self) private var store
    let tx: Transaction
    var showDate = false

    var body: some View {
        let cat = store.category(tx.categoryID)
        HStack(spacing: 12) {
            CategoryIcon(category: cat, size: 42)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Text(tx.title).font(.body.weight(.semibold)).lineLimit(1)
                    if tx.commitmentID != nil {
                        Image(systemName: "pin.fill").font(.caption2).foregroundStyle(Theme.commit)
                    }
                    if tx.excluded {
                        Image(systemName: "eye.slash").font(.caption2).foregroundStyle(Theme.muted)
                    }
                }
                Text(subtitle(cat)).font(.caption).foregroundStyle(Theme.muted).lineLimit(1)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 3) {
                amountView
                Text(showDate ? Fmt.shortDate(tx.date) : Fmt.time(tx.date)).font(.caption2).foregroundStyle(Theme.muted)
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }

    @ViewBuilder var amountView: some View {
        switch tx.flow {
        case .expense:
            Money(value: -(tx.amount), font: .body.weight(.bold), color: tx.excluded ? Theme.muted : .primary)
        case .income, .refund:
            Money(value: tx.amount, font: .body.weight(.bold), color: Theme.income, sign: true)
        case .internalTransfer:
            HStack(spacing: 3) {
                Image(systemName: "arrow.left.arrow.right").font(.caption2)
                Money(value: tx.amount, font: .body.weight(.semibold), color: Theme.muted)
            }.foregroundStyle(Theme.muted)
        }
    }

    func subtitle(_ cat: Category) -> String {
        var parts = [Lang.isArabic ? cat.nameAR : cat.nameEN]
        if let acc = store.account(tx.accountID) { parts.append(acc.name) }
        if let cur = tx.originalCurrency, let orig = tx.originalAmount { parts.append("\(Fmt.number(orig)) \(cur)") }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Stat tile

struct StatTile: View {
    let symbol: String
    let title: String
    let value: Double?
    var text: String? = nil
    var caption: String? = nil
    var tint: Color = Theme.brand
    var progress: Double? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: symbol).font(.footnote.weight(.bold)).foregroundStyle(tint)
                Text(title).font(.footnote.weight(.semibold)).foregroundStyle(Theme.muted).lineLimit(1)
            }
            if let value {
                Money(value: value, font: Theme.money(22), decimals: 0)
            } else if let text {
                Text(text).font(Theme.money(20)).lineLimit(1).minimumScaleFactor(0.6)
            }
            if let progress { Bar(value: progress, color: tint, height: 6) }
            if let caption {
                Text(caption).font(.caption).foregroundStyle(Theme.muted).lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 112, alignment: .topLeading)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Theme.stroke, lineWidth: 1))
    }
}

// MARK: - Screen background

struct ScreenBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .background(Theme.bg.ignoresSafeArea())
    }
}

extension View {
    func screenBackground() -> some View { modifier(ScreenBackground()) }
}

// MARK: - Amount field

struct AmountField: View {
    let title: String
    @Binding var value: Double

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            TextField("0", value: $value, format: .number.precision(.fractionLength(0...2)))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 140)
                .font(.body.weight(.semibold).monospacedDigit())
            Text(Fmt.currency).foregroundStyle(Theme.muted)
        }
    }
}

// MARK: - Non-lazy grid (safe inside List / Form rows)

struct RowGrid<Item: Identifiable, Cell: View>: View {
    let items: [Item]
    var columns: Int = 4
    var spacing: CGFloat = 8
    var rowSpacing: CGFloat = 12
    @ViewBuilder let cell: (Item) -> Cell

    struct Row: Identifiable {
        let id: Int
        let items: [Item]
    }

    var rows: [Row] {
        stride(from: 0, to: items.count, by: columns).map { start in
            Row(id: start, items: Array(items[start..<min(items.count, start + columns)]))
        }
    }

    var body: some View {
        VStack(spacing: rowSpacing) {
            ForEach(rows) { row in
                HStack(alignment: .top, spacing: spacing) {
                    ForEach(row.items) { item in
                        cell(item).frame(maxWidth: .infinity)
                    }
                    if row.items.count < columns {
                        ForEach(0..<(columns - row.items.count), id: \.self) { _ in
                            Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
                        }
                    }
                }
            }
        }
    }
}
