import SwiftUI
import XCTest
@testable import BraintreePayPalSavedPaymentMethod

/// Renders each row on its own. The accessibility truncation bug this suite guards against lived
/// entirely inside `EditFIRow`'s layout, where no view model assertion could see it.
final class PayPalSavedPaymentMethodRows_RenderTests: SavedPaymentMethodRenderTestCase {

    // MARK: - Helpers

    private func row(_ content: EditFIRow.Content) -> EditFIRow {
        EditFIRow(content: content, style: PayPalSavedPaymentMethodViewStyle(), onEdit: {})
    }

    // MARK: - Glyph selection

    /// A card with no art and a bank with no art must not render the same glyph.
    func testRender_cardAndBankFallbackGlyphsDiffer() throws {
        let card = try instrument(type: "CARD", label: "Visa", lastDigits: "1234", imageURL: nil)
        let bank = try instrument(type: "BANK", label: "Visa", lastDigits: "1234", imageURL: nil)

        let cardImage = try render(row(.instrument(card))).pngData()
        let bankImage = try render(row(.instrument(bank))).pngData()

        XCTAssertNotEqual(cardImage, bankImage)
    }

    /// Same label and digits, different type. A card renders card art plus its last digits; PayPal
    /// Credit renders the label alone, so the two must not produce identical output.
    func testRender_payPalCreditDiffersFromACardWithTheSameFields() throws {
        let credit = try instrument(type: "PAYPAL_CREDIT", label: "PayPal Credit", lastDigits: "1234")
        let card = try instrument(type: "CARD", label: "PayPal Credit", lastDigits: "1234")

        let creditImage = try render(row(.instrument(credit))).pngData()
        let cardImage = try render(row(.instrument(card))).pngData()

        XCTAssertNotEqual(creditImage, cardImage)
    }

    // MARK: - FI text and glyph

    /// Only a regular card or bank shows its digits; every PayPal product and any type this SDK version
    /// doesn't know shows its label, and gets no generic glyph when PayPal sends no art.
    func testFIText_andFallbackGlyph_dependOnWhetherItIsARegularCardOrBank() throws {
        let cases: [(name: String, fi: PayPalSavedPaymentMethod, text: String, glyph: String?)] = [
            ("card", try instrument(type: "CARD", label: "Visa", lastDigits: "3339"), "••3339", "CardFundingIcon"),
            ("bank", try instrument(type: "BANK", label: "Chase", lastDigits: "0199"), "••0199", "BankFundingIcon"),
            ("card without digits", try instrument(type: "CARD", label: "Visa", lastDigits: nil), "Visa", nil),
            ("PayPal Debit", try instrument(type: "PPDC", label: "PayPal Debit", lastDigits: "1234"), "PayPal Debit", nil),
            (
                "PayPal Credit",
                try instrument(type: "PAYPAL_CREDIT", label: "PayPal Credit", lastDigits: "2687", subtype: "PPC_US_V2"),
                "PayPal Credit",
                nil
            ),
            (
                "Pay Monthly",
                try instrument(type: "PAYPAL_CREDIT", label: "Pay Monthly", lastDigits: "0000", subtype: "PAY_LATER_LONG_TERM_US"),
                "Pay Monthly",
                nil
            ),
            (
                "Pay in 4",
                try instrument(type: "PAYPAL_CREDIT", label: "Pay in 4", lastDigits: "0000", subtype: "PAY_LATER_US"),
                "Pay in 4",
                nil
            ),
            ("PayPal balance", try instrument(type: "BALANCE", label: "PayPal balance", lastDigits: nil), "PayPal balance", nil)
        ]

        for entry in cases {
            let row = row(.instrument(entry.fi))
            XCTAssertEqual(row.fiText(for: entry.fi), entry.text, entry.name)
            XCTAssertEqual(row.fallbackGlyphName(for: entry.fi), entry.glyph, entry.name)
        }
    }

    // MARK: - Accessibility label

    /// VoiceOver must read the digits one by one, and PayPal products by their label alone.
    func testFIAccessibilityLabel_readsDigitsIndividuallyAndCreditByLabel() throws {
        let cases: [(fi: PayPalSavedPaymentMethod, expected: String)] = [
            (try instrument(type: "CARD", label: "Visa", lastDigits: "1234"), "Visa, ending in 1 2 3 4"),
            (try instrument(type: "BANK", label: "Chase", lastDigits: "0199"), "Chase, ending in 0 1 9 9"),
            (try instrument(type: "PAYPAL_CREDIT", label: "PayPal Credit", lastDigits: "1234"), "PayPal Credit"),
            (try instrument(type: "PPDC", label: "PayPal Debit", lastDigits: "1234"), "PayPal Debit"),
            (try instrument(type: "CARD", label: "Visa", lastDigits: nil), "Visa"),
            (try instrument(type: "CARD", label: nil, lastDigits: "1234"), "ending in 1 2 3 4"),
            (try instrument(type: "CARD", label: "", lastDigits: "1234"), "ending in 1 2 3 4"),
            (try instrument(type: "PPDC", label: nil, lastDigits: nil), "Saved payment method")
        ]

        for (fi, expected) in cases {
            XCTAssertEqual(row(.instrument(fi)).fiAccessibilityLabel(for: fi), expected)
        }
    }

    /// With the brand mark hidden, the pill is the only thing VoiceOver reads, so it names PayPal itself.
    func testFIAccessibilityLabel_whenTheBrandMarkIsHidden_namesPayPal() throws {
        let fi = try instrument(type: "CARD", label: "Visa", lastDigits: "1234")
        let style = PayPalSavedPaymentMethodViewStyle(showPayPalLogo: false, showPayPalLabel: false)
        let row = EditFIRow(content: .instrument(fi), style: style, onEdit: {})

        XCTAssertEqual(row.fiAccessibilityLabel(for: fi), "PayPal, Visa, ending in 1 2 3 4")
    }

    /// An email, editable or not, gets the same "PayPal, " prefix as a card when the brand mark is hidden.
    func testEmailAccessibilityLabel_namesPayPalOnlyWhenTheBrandMarkIsHidden() {
        let email = "buyer@example.com"
        let hiddenBrand = PayPalSavedPaymentMethodViewStyle(showPayPalLogo: false, showPayPalLabel: false)

        for isEditable in [true, false] {
            let content = EditFIRow.Content.displayOnly(email: email, isEditable: isEditable)

            XCTAssertEqual(row(content).emailAccessibilityLabel(email), email)
            XCTAssertEqual(
                EditFIRow(content: content, style: hiddenBrand, onEdit: {}).emailAccessibilityLabel(email),
                "PayPal, buyer@example.com"
            )
        }
    }

    // MARK: - Credit messaging

    private func creditRow(learnMoreText: String? = "Learn more", linkColor: UIColor? = nil) -> CreditMessagingRow {
        CreditMessagingRow(
            style: PayPalSavedPaymentMethodViewStyle(
                container: .init(creditMessaging: .init(linkColor: linkColor))
            ),
            message: "Or 4 interest-free payments of $324.50.",
            learnMoreText: learnMoreText,
            learnMoreURL: URL(string: "https://example.com/lander"),
            onLearnMore: {}
        )
    }

    func testAttributedMessage_withLearnMore_linksTheURLAndUnderlinesWithoutALinkColor() throws {
        let message = creditRow().attributedMessage
        let link = try XCTUnwrap(message.runs.first { $0.link != nil })

        XCTAssertEqual(String(message[link.range].characters), "Learn more")
        XCTAssertEqual(link.link, URL(string: "https://example.com/lander"))
        XCTAssertEqual(link.underlineStyle, .single)
    }

    func testAttributedMessage_withALinkColor_doesNotUnderline() throws {
        let message = creditRow(linkColor: .systemBlue).attributedMessage
        let link = try XCTUnwrap(message.runs.first { $0.link != nil })

        XCTAssertNil(link.underlineStyle)
    }

    func testAttributedMessage_withoutLearnMoreText_hasNoLink() {
        for text in [nil, ""] {
            let message = creditRow(learnMoreText: text).attributedMessage

            XCTAssertEqual(String(message.characters), "Or 4 interest-free payments of $324.50.")
            XCTAssertFalse(message.runs.contains { $0.link != nil })
        }
    }

    // MARK: - Child rows in isolation

    func testRender_editFIRow_allContentCases() throws {
        let cases: [EditFIRow.Content] = [
            .instrument(try instrument()),
            .displayOnly(email: "buyer@example.com", isEditable: true),
            .displayOnly(email: "buyer@example.com", isEditable: false),
            .addInstrumentRequired,
            .brandOnly
        ]

        for content in cases {
            try render(
                EditFIRow(content: content, style: PayPalSavedPaymentMethodViewStyle(), onEdit: {})
            )
        }
    }

    // MARK: - Accessibility layout

    /// `EditFIRow` uses `ViewThatFits` to fall back to a stacked layout. At the largest
    /// accessibility sizes the side-by-side layout no longer fits and the account digits
    /// previously truncated to `··1…`, hiding which card would be charged.
    func testRender_instrumentRow_atEveryDynamicTypeSize() throws {
        let sizes: [DynamicTypeSize] = [
            .xSmall, .large, .xxxLarge,
            .accessibility1, .accessibility3, .accessibility5
        ]

        for size in sizes {
            try render(row(.instrument(try instrument())), typeSize: size)
        }
    }

    func testRender_instrumentRow_atNarrowWidthUsesStackedLayout() throws {
        try render(row(.instrument(try instrument())), width: 200, typeSize: .accessibility5)
    }

    /// Brand-only has no pill, so the stacked layout must not add its row spacing below the brand mark.
    func testRender_brandOnlyRow_whenStacked_isNoTallerThanTheBrandMark() throws {
        let style = PayPalSavedPaymentMethodViewStyle()
        let row = try render(row(.brandOnly), width: 60, typeSize: .accessibility5)
        let brandMark = try render(PayPalBrandCluster(style: style), width: 60, typeSize: .accessibility5)

        XCTAssertEqual(row.size.height, brandMark.size.height)
    }

    func testRender_longLabelTruncatesWithoutTrapping() throws {
        let fi = try instrument(label: String(repeating: "Very Long Bank Name ", count: 10))
        try render(row(.instrument(fi)), typeSize: .accessibility5)
    }

    // MARK: - Tap target

    func testEditTapArea_withTheLogo_doesNotGrowTheRow() throws {
        XCTAssertEqual(rowHeight(row(.instrument(try instrument()))), EditFIStyleDefaultConstants.payPalLogoSide)
        XCTAssertEqual(
            rowHeight(row(.displayOnly(email: "buyer@example.com", isEditable: true))),
            EditFIStyleDefaultConstants.payPalLogoSide
        )
    }

    /// Without the brand mark the row is only as tall as the ~28pt pill and must stay that way.
    func testEditTapArea_withTheBrandMarkHidden_doesNotGrowTheRow() throws {
        let style = PayPalSavedPaymentMethodViewStyle(showPayPalLogo: false, showPayPalLabel: false)
        let height = rowHeight(EditFIRow(content: .instrument(try instrument()), style: style, onEdit: {}))

        XCTAssertLessThan(height, EditFIStyleDefaultConstants.minimumTapTargetSide)
    }

    /// Stacked, the pill has its own row below the brand mark, so it gets no extra tap height.
    func testEditTapArea_whenStacked_doesNotGrowThePillRow() throws {
        let height = rowHeight(row(.instrument(try instrument())), width: 120)
        let brandMarkAndSpacing = EditFIStyleDefaultConstants.payPalLogoSide + EditFIStyleDefaultConstants.stackedLayoutSpacing

        XCTAssertGreaterThan(height, brandMarkAndSpacing)
        XCTAssertLessThan(height - brandMarkAndSpacing, EditFIStyleDefaultConstants.minimumTapTargetSide)
    }

    /// A row already on screen must shrink back when the brand mark is hidden or the text gets smaller,
    /// rather than keeping the height its tap area had before.
    func testEditTapArea_onScreen_letsTheRowShrinkAgain() throws {
        let fi = try instrument()
        let hiddenBrand = PayPalSavedPaymentMethodViewStyle(showPayPalLogo: false, showPayPalLabel: false)
        let withLogo = EditFIRow(content: .instrument(fi), style: PayPalSavedPaymentMethodViewStyle(), onEdit: {})
        let withoutBrand = EditFIRow(content: .instrument(fi), style: hiddenBrand, onEdit: {})
        let pillHeight = rowHeight(withoutBrand)

        let host = HostedRow(withLogo)
        defer { host.tearDown() }
        XCTAssertEqual(host.height, EditFIStyleDefaultConstants.payPalLogoSide)

        host.show(withoutBrand)
        XCTAssertEqual(host.height, pillHeight, "hiding the brand mark")

        host.show(withoutBrand, typeSize: .xxxLarge)
        XCTAssertGreaterThan(host.height, pillHeight)
        host.show(withoutBrand)
        XCTAssertEqual(host.height, pillHeight, "making the text smaller")
    }

    private func rowHeight(_ row: EditFIRow, width: CGFloat = 393) -> CGFloat {
        let host = HostedRow(row, width: width)
        defer { host.tearDown() }
        return host.height
    }

    // MARK: - Add instrument required

    func testAddInstrumentMessage_underlinesOnlyTheAction() {
        let message = AddInstrumentPrompt(font: .body, actionFont: .body.weight(.medium), textColor: .black).message

        XCTAssertEqual(String(message.characters), "To continue, add a card")
        for run in message.runs {
            let text = String(message[run.range].characters)
            XCTAssertEqual(run.underlineStyle, text == "add a card" ? .single : nil, text)
        }
    }

    /// The prompt goes under "PayPal" instead of beside it, so the row is taller than the brand mark alone.
    func testAddInstrumentRow_withTheBrandMark_putsThePromptUnderTheLabel() {
        let brandOnly = rowHeight(row(.brandOnly))
        let addInstrument = rowHeight(row(.addInstrumentRequired))

        XCTAssertEqual(brandOnly, EditFIStyleDefaultConstants.payPalLogoSide)
        XCTAssertGreaterThan(addInstrument, brandOnly)
    }

    func testAddInstrumentAccessibilityLabel_namesPayPalOnlyWhenTheBrandMarkIsHidden() {
        let hiddenBrand = PayPalSavedPaymentMethodViewStyle(showPayPalLogo: false, showPayPalLabel: false)

        XCTAssertEqual(row(.addInstrumentRequired).addInstrumentAccessibilityLabel, "To continue, add a card")
        XCTAssertEqual(
            EditFIRow(content: .addInstrumentRequired, style: hiddenBrand, onEdit: {}).addInstrumentAccessibilityLabel,
            "PayPal, To continue, add a card"
        )
    }
}

/// Keeps one hosting controller on screen across updates, so the row keeps its identity and any state,
/// like it does in an app when the merchant changes the style.
@MainActor
private final class HostedRow {

    private let host: UIHostingController<AnyView>
    private let window: UIWindow
    private let width: CGFloat

    init(_ row: some View, width: CGFloat = 393) {
        self.width = width
        host = UIHostingController(rootView: AnyView(EmptyView()))
        if #available(iOS 16.4, *) {
            host.safeAreaRegions = []
        }
        window = UIWindow(frame: CGRect(x: 0, y: 0, width: width, height: 400))
        window.rootViewController = host
        window.makeKeyAndVisible()
        show(row)
    }

    var height: CGFloat {
        host.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude)).height
    }

    func show(_ row: some View, typeSize: DynamicTypeSize = .large) {
        host.rootView = AnyView(row.dynamicTypeSize(typeSize).frame(width: width))
        for _ in 0..<2 {
            host.view.layoutIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
    }

    func tearDown() {
        window.isHidden = true
    }
}
