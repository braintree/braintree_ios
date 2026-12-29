# ``BraintreeVenmo``

Accept Venmo payments.

## Overview

`BraintreeVenmo` lets customers pay with Venmo. The SDK switches to the Venmo app, where the customer approves the payment, and then returns to your app with a payment method nonce that you send to your server.

Add `BraintreeVenmo` to your target alongside `BraintreeCore`.

### Tokenize a Venmo account

Create a ``BTVenmoClient`` with your client token or tokenization key and a universal link dedicated to Braintree app switch returns, describe the payment with a ``BTVenmoRequest``, and call `tokenize`. On success you receive a ``BTVenmoAccountNonce``; send its `nonce` to your server to create a transaction or vault the account.

```swift
import BraintreeVenmo

let venmoClient = BTVenmoClient(
    authorization: "<CLIENT_TOKEN_OR_TOKENIZATION_KEY>",
    universalLink: URL(string: "https://example.com/braintree-payments")!
)
let request = BTVenmoRequest(paymentMethodUsage: .singleUse)

do {
    let venmoNonce = try await venmoClient.tokenize(request)
    // Send venmoNonce.nonce to your server
} catch let error as BTVenmoError {
    if error == .canceled {
        // The customer canceled the flow
    } else {
        // Handle other Venmo errors
    }
} catch {
    // Handle other errors, such as networking failures
}
```

A completion-handler version of `tokenize` is also available.

### Handle the return from Venmo

The client registers itself with `BTAppContextSwitcher` in `BraintreeCore`. Forward the URL your app receives when the customer returns from Venmo, as described in the `BraintreeCore` documentation, so the SDK can finish the flow.

### Save Venmo for future payments

To vault the Venmo account from the client, use `.multiUse` as the ``BTVenmoPaymentMethodUsage``, set `vault` to `true` on the request, and authorize the client with a client token created with a customer ID. A single-use nonce can't be vaulted.

### Send customers to the App Store

If the app switch to Venmo can't complete, for example because the Venmo app isn't installed, tokenization fails with ``BTVenmoError/appSwitchFailed``. Call `openVenmoAppPageInAppStore()` on the client to send the customer to the Venmo app's App Store page.

## Topics

### Starting a payment

- ``BTVenmoClient``
- ``BTVenmoRequest``
- ``BTVenmoPaymentMethodUsage``

### Describing the order

- ``BTVenmoLineItem``
- ``BTVenmoLineItemKind``

### Handling results

- ``BTVenmoAccountNonce``

### Handling errors

- ``BTVenmoError``
- ``BTVenmoAppSwitchError``
