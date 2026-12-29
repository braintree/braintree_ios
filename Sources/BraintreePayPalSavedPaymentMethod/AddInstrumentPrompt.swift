import SwiftUI

/// The warning icon and "To continue, add a card", shown when the buyer must add a funding instrument.
struct AddInstrumentPrompt: View {

    /// Hardcoded in English: PayPal returns only an error code for this state, not the text.
    static let prompt = "To continue, "
    static let action = "add a card"
    static let text = prompt + action

    let font: Font
    let actionFont: Font
    let textColor: Color

    // MARK: - Internal Properties

    /// "add a card" is underlined in a medium weight, like the "Learn more" link. Internal for testing.
    var message: AttributedString {
        var prompt = AttributedString(Self.prompt)
        prompt.font = font

        var action = AttributedString(Self.action)
        action.font = actionFont
        action.underlineStyle = .single

        return prompt + action
    }

    // MARK: - Body

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: EditFIStyleDefaultConstants.addInstrumentIconSpacing) {
            icon
            // Wraps rather than truncates at large text sizes, so the action stays readable.
            Text(message)
                .foregroundColor(textColor)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Subviews

    /// Centered on a one-line box in the message's font, so it stays beside the first line when the message wraps.
    private var icon: some View {
        Text("A")
            .font(font)
            .lineLimit(1)
            .opacity(0)
            .frame(width: EditFIStyleDefaultConstants.addInstrumentIconSide)
            .frame(minHeight: EditFIStyleDefaultConstants.addInstrumentIconSide)
            .overlay(
                Image("AddInstrumentWarning", bundle: .payPalSavedPaymentMethod)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(
                        width: EditFIStyleDefaultConstants.addInstrumentIconSide,
                        height: EditFIStyleDefaultConstants.addInstrumentIconSide
                    )
                    .foregroundColor(Color(uiColor: EditFIStyleDefaultConstants.addInstrumentIconColor))
            )
    }
}
