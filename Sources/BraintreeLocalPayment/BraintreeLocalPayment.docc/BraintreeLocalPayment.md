# ``BraintreeLocalPayment``

Accept local payment methods.

## Overview

`BraintreeLocalPayment` lets customers pay with local, bank-based and alternative payment methods, such as iDEAL. The customer approves the payment in a web authentication session, and you receive a payment method nonce to send to your server.

Add `BraintreeLocalPayment` to your target alongside `BraintreeCore`. Local Payments require PayPal to be enabled for your merchant account in the Braintree Control Panel.

### Start a local payment

Create a ``BTLocalPaymentClient`` with your client token or tokenization key, then describe the payment with a ``BTLocalPaymentRequest``. Set the request's `localPaymentFlowDelegate` to an object that conforms to ``BTLocalPaymentRequestDelegate``; the property is weak, so keep a strong reference to your delegate.

When the payment is created, the SDK calls `localPaymentStarted(_:paymentID:start:)` with the payment ID. Use it for any setup, such as preparing webhooks, and then call `start()` to continue the flow. Calling `start` on the client then presents the web authentication session. On success you receive a ``BTLocalPaymentResult``; send its `nonce` to your server.

```swift
import BraintreeLocalPayment

class CheckoutViewController: UIViewController, BTLocalPaymentRequestDelegate {

    let localPaymentClient = BTLocalPaymentClient(authorization: "<CLIENT_TOKEN_OR_TOKENIZATION_KEY>")

    func startLocalPayment() async {
        let request = BTLocalPaymentRequest(
            paymentType: "ideal",
            amount: "10.00",
            currencyCode: "EUR"
        )
        request.localPaymentFlowDelegate = self

        do {
            let result = try await localPaymentClient.start(request)
            // Send result.nonce to your server
        } catch let error as BTLocalPaymentError {
            if case .canceled = error {
                // The customer canceled the flow
            } else {
                // Handle other local payment errors
            }
        } catch {
            // Handle other errors, such as networking failures
        }
    }

    // MARK: - BTLocalPaymentRequestDelegate

    func localPaymentStarted(_ request: BTLocalPaymentRequest, paymentID: String, start: @escaping () -> Void) {
        // Use paymentID for any preprocessing, then continue the flow
        start()
    }
}
```

A completion-handler version of `start` is also available.

## Topics

### Starting a payment

- ``BTLocalPaymentClient``
- ``BTLocalPaymentRequest``
- ``BTLocalPaymentRequestDelegate``

### Handling results

- ``BTLocalPaymentResult``

### Handling errors

- ``BTLocalPaymentError``
