import SwiftUI

/// Layout scale shared by every dashboard tab: 4 / 8 / 12 / 16 / 24 / 32.
enum Space {
    static let xxs: CGFloat = 4
    static let xs: CGFloat = 8
    static let sm: CGFloat = 12
    static let md: CGFloat = 16
    static let lg: CGFloat = 24
    static let xl: CGFloat = 32
}

/// Corner radii. Cards stay soft, chips stay tight.
enum Radius {
    static let chip: CGFloat = 9
    static let field: CGFloat = 12
    static let card: CGFloat = 18
}

/// Shared dashboard type sizes.
/// Numbers use `.monospacedDigit()` at the call site instead of a monospaced typeface.
enum Typography {
    static let pageTitle = Font.system(size: 30, weight: .bold, design: .rounded)
    static let section = Font.system(size: 16, weight: .semibold)
    static let body = Font.system(size: 13)
    static let bodyMedium = Font.system(size: 13, weight: .medium)
    static let bodySemibold = Font.system(size: 13, weight: .semibold)
    static let caption = Font.system(size: 12)
    static let captionMedium = Font.system(size: 12, weight: .medium)
    static let hero = Font.system(size: 40, weight: .semibold)
    static let metric = Font.system(size: 24, weight: .semibold, design: .rounded)
}

extension View {
    func kodauCard(padding: CGFloat = Space.md) -> some View {
        self.padding(padding).frame(maxWidth: .infinity, alignment: .leading).auraPanel()
    }
}

/// Shared page frame: identical title position and top padding on every tab.
struct PageScaffold<Content: View>: View {
    private let title: String
    private let subtitle: String
    private let content: Content

    init(_ title: String, subtitle: String = "", @ViewBuilder content: () -> Content) {
        self.title = title
        self.subtitle = subtitle
        self.content = content()
    }

    var body: some View {
        let home = title == "Gõ thử"
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .leading) {
                GeometryReader { geo in
                    AuraArtwork()
                        .frame(width: geo.size.width * (home ? 0.57 : 0.47))
                        .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .white, location: 0.14),
                            .init(color: .white, location: 0.86), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }.accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 7) {
                    Text(title)
                        .font(home ? .system(size: 38, weight: .bold, design: .rounded) : Typography.pageTitle)
                        .foregroundStyle(LinearGradient(colors: [.white, Color(hex:0xD6DAFF)], startPoint: .top, endPoint: .bottom))
                        .accessibilityAddTraits(.isHeader)
                    if !subtitle.isEmpty {
                        Text(subtitle).font(.system(size: 13)).foregroundStyle(Aura.muted)
                            .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: home ? 340 : 390, alignment: .leading)
                .padding(.leading, Space.lg)
            }
            .frame(height: home ? 137 : 106)
            content
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

/// Single compact callout shown only when something needs the user's attention.
struct CalloutBanner: View {
    let icon: String
    let title: String
    var message: String? = nil
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: Space.sm) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.orange)

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(Typography.bodySemibold)
                if let message {
                    Text(message)
                        .font(Typography.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: Space.xs)

            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
            }
        }
        .padding(.horizontal, Space.sm)
        .padding(.vertical, Space.xs)
        .background(
            Color.primary.opacity(0.04),
            in: RoundedRectangle(cornerRadius: Radius.field, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Radius.field, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }
}

/// Wrapping flow layout: children never clip; an oversized child wraps inside the available width.
struct FlowLayout: Layout {
    var spacing: CGFloat = Space.xs

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var rowWidth: CGFloat = 0
        var widestRow: CGFloat = 0
        var totalHeight: CGFloat = 0
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = measuredSize(of: subview, maxWidth: maxWidth)
            if rowWidth > 0, rowWidth + spacing + size.width > maxWidth {
                totalHeight += rowHeight + spacing
                widestRow = max(widestRow, rowWidth)
                rowWidth = 0
                rowHeight = 0
            }
            rowWidth += (rowWidth > 0 ? spacing : 0) + size.width
            rowHeight = max(rowHeight, size.height)
        }

        totalHeight += rowHeight
        widestRow = max(widestRow, rowWidth)
        return CGSize(width: proposal.width ?? widestRow, height: totalHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = measuredSize(of: subview, maxWidth: bounds.width)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }

    private func measuredSize(of subview: LayoutSubview, maxWidth: CGFloat) -> CGSize {
        let ideal = subview.sizeThatFits(.unspecified)
        guard ideal.width > maxWidth, maxWidth.isFinite else { return ideal }
        return subview.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
    }
}
