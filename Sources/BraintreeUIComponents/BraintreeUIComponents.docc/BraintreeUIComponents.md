# ``BraintreeUIComponents``

Drop-in payment buttons and card fields.

## Overview

`BraintreeUIComponents` provides SwiftUI views that handle the payment flow for you: branded PayPal, PayPal Pay Later and Venmo buttons, and a card entry form with validation. Each view creates the matching Braintree client, starts the flow when the customer interacts with it, and returns a payment method nonce that you send to your server.

Add `BraintreeUIComponents` to your target alongside `BraintreeCore` and the modules for the payment methods you use: `BraintreeCard` for ``CardFields``, `BraintreePayPal` for ``PayPalButton`` and ``PayPalPayLaterButton``, and `BraintreeVenmo` for ``VenmoButton``.

### Add a payment button

Create the button with your client token or tokenization key, the request that describes the payment, and a completion handler. The completion handler receives the nonce on success or an error on failure or cancellation. The PayPal and Venmo buttons need a universal link dedicated to Braintree app switch returns.

```swift
import BraintreeCore
import BraintreePayPal
import BraintreeUIComponents
import SwiftUI

struct CheckoutView: View {

    var body: some View {
        PayPalButton(
            authorization: "<CLIENT_TOKEN_OR_TOKENIZATION_KEY>",
            universalLink: URL(string: "https://example.com/braintree-payments")!,
            request: BTPayPalCheckoutRequest(amount: "10.00"),
            color: .blue
        ) { nonce, error in
            if let nonce {
                // Send nonce.nonce to your server
            } else if let error {
                // Handle the error, including cancellation
            }
        }
    }
}
```

``PayPalPayLaterButton`` and ``VenmoButton`` work the same way. Choose a color with ``PayPalButtonColor``, ``PayPalPayLaterButtonColor`` or ``VenmoButtonColor``. Button widths are limited to a supported range.

### Collect card details

``CardFields`` renders the card number, expiration date and CVV fields. It validates input, detects the card brand and moves focus between fields. It doesn't include a submit button. Use `onValidityChange` to enable your own button, and call the `submit` closure it provides to tokenize the card.

```swift
import BraintreeCard
import BraintreeUIComponents
import SwiftUI

struct CardCheckoutView: View {

    @State private var isFormValid = false
    @State private var submit: (() -> Void)?

    var body: some View {
        VStack {
            CardFields(
                authorization: "<CLIENT_TOKEN_OR_TOKENIZATION_KEY>",
                card: BTCard()
            ) { nonce, error in
                if let nonce {
                    // Send nonce.nonce to your server
                } else if let error {
                    // Handle the error
                }
            }
            .onValidityChange { isValid, submitAction in
                isFormValid = isValid
                submit = submitAction
            }

            Button("Pay") { submit?() }
                .disabled(!isFormValid)
        }
    }
}
```

## Topics

### Accepting PayPal

- ``PayPalButton``
- ``PayPalPayLaterButton``

### Accepting Venmo

- ``VenmoButton``

### Collecting card details

- ``CardFields``

### Styling payment buttons

- ``PayPalButtonColor``
- ``PayPalPayLaterButtonColor``
- ``VenmoButtonColor``
