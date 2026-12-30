# ``BraintreePayPalMessaging``

Display PayPal messaging.

## Overview

`BraintreePayPalMessaging` shows PayPal messages that promote offers such as Pay Later and PayPal Credit, for example "Pay in 4 interest-free payments of $25.00". Place a message near a price or in your checkout to make customers aware of the financing options available to them.

Add `BraintreePayPalMessaging` to your target alongside `BraintreeCore`.

This module is in beta. Its public API may change or be removed in future releases. Messaging is currently supported only for buyers located in the US.

### Display a message

Create a ``BTPayPalMessagingView`` with your client token or tokenization key, add it to your view hierarchy, and call `start` with a ``BTPayPalMessagingRequest`` that describes the message. Set a ``BTPayPalMessagingDelegate`` to find out when the message has rendered or failed.

```swift
import BraintreePayPalMessaging

class ProductViewController: UIViewController, BTPayPalMessagingDelegate {

    let messagingView = BTPayPalMessagingView(authorization: "<CLIENT_TOKEN_OR_TOKENIZATION_KEY>")

    override func viewDidLoad() {
        super.viewDidLoad()

        messagingView.delegate = self
        messagingView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(messagingView)
        NSLayoutConstraint.activate([
            messagingView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            messagingView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            messagingView.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            messagingView.heightAnchor.constraint(equalToConstant: 80)
        ])

        messagingView.start(BTPayPalMessagingRequest(amount: 100.00))
    }

    func didSelect(_ payPalMessagingView: BTPayPalMessagingView) { }
    func willApply(_ payPalMessagingView: BTPayPalMessagingView) { }
    func willAppear(_ payPalMessagingView: BTPayPalMessagingView) { }
    func didAppear(_ payPalMessagingView: BTPayPalMessagingView) { }

    func onError(_ payPalMessagingView: BTPayPalMessagingView, error: Error) {
        // Handle the error, for example by hiding the message view
    }
}
```

In SwiftUI, use ``BTPayPalMessagingView/Representable`` instead.

### Customize the message

Pass options to ``BTPayPalMessagingRequest`` to match the message to the context: the `amount` the message is based on, the ``BTPayPalMessagingPageType`` it appears on, a preferred ``BTPayPalMessagingOfferType``, and the logo, alignment and color of the text.

## Topics

### Displaying messages

- ``BTPayPalMessagingView``
- ``BTPayPalMessagingDelegate``

### Configuring the message

- ``BTPayPalMessagingRequest``
- ``BTPayPalMessagingPageType``
- ``BTPayPalMessagingOfferType``

### Styling the message

- ``BTPayPalMessagingLogoType``
- ``BTPayPalMessagingTextAlignment``
- ``BTPayPalMessagingColor``

### Handling errors

- ``BTPayPalMessagingError``
