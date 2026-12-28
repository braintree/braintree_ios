import SwiftUI

/// The PayPal brand mark: `[badge] PayPal`. Shared by the loaded row and the loading skeleton
/// so the brand stays visible while the FI loads. `belowLabel` sits under "PayPal", beside the badge.
struct PayPalBrandCluster<BelowLabel: View>: View {

    let style: PayPalSavedPaymentMethodViewStyle
    let belowLabel: BelowLabel

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    // MARK: - Private Properties

    private var labelFont: Font {
        PayPalSavedPaymentMethodFont.font(
            size: EditFIStyleGuard.fontSize(
                style.container?.label?.fontSize,
                base: style.componentAppearance?.baseFontSize,
                default: EditFIStyleDefaultConstants.labelFontSize
            ),
            dynamicTypeSize: dynamicTypeSize,
            name: style.componentAppearance?.fontName,
            weight: .bold
        )
    }

    /// The PayPal logo (48×30 artwork) sits in a square (1:1) container. `logo.width` sets the
    /// side (default 48); the artwork scales to fit inside, preserving its own aspect ratio.
    private var logoSide: CGFloat {
        EditFIStyleGuard.dimension(style.container?.logo?.width, default: EditFIStyleDefaultConstants.payPalLogoSide)
    }

    // MARK: - Initializer

    init(style: PayPalSavedPaymentMethodViewStyle, @ViewBuilder belowLabel: () -> BelowLabel) {
        self.style = style
        self.belowLabel = belowLabel()
    }

    // MARK: - Body

    var body: some View {
        // The badge stays centered on "PayPal", so content below the label doesn't move the brand mark.
        HStack(
            alignment: .payPalLabelCenter,
            spacing: EditFIStyleGuard.dimension(
                style.container?.label?.leadingGap,
                default: EditFIStyleDefaultConstants.labelLeadingGap
            )
        ) {
            if style.showPayPalLogo {
                Image("PayPalBadge", bundle: .payPalSavedPaymentMethod)
                    .resizable()
                    .scaledToFit()
                    .frame(width: logoSide, height: logoSide)
                    .accessibilityLabel("PayPal logo")
            }
            VStack(alignment: .leading, spacing: EditFIStyleDefaultConstants.belowLabelSpacing) {
                if style.showPayPalLabel {
                    Text("PayPal")
                        .font(labelFont)
                        .foregroundColor(style.resolvedTextColor)
                        .fixedSize()
                        .alignmentGuide(.payPalLabelCenter) { $0[VerticalAlignment.center] }
                }
                belowLabel
            }
        }
    }
}

extension PayPalBrandCluster where BelowLabel == EmptyView {

    init(style: PayPalSavedPaymentMethodViewStyle) {
        self.init(style: style) { EmptyView() }
    }
}

// MARK: - VerticalAlignment

private extension VerticalAlignment {

    /// The vertical center of the "PayPal" label, or of the label's column when the label is hidden.
    enum PayPalLabelCenter: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat {
            context[VerticalAlignment.center]
        }
    }

    static let payPalLabelCenter = VerticalAlignment(PayPalLabelCenter.self)
}
