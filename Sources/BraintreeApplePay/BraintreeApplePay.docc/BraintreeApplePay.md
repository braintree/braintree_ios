# ``BraintreeApplePay``

Accept Apple Pay payments.

## Overview

`BraintreeApplePay` is part of the Braintree iOS SDK. It depends on `BraintreeCore`; add both to your target.

Before you begin, enable Apple Pay in the Braintree Control Panel and add the Apple Pay capability with your merchant identifier to your app.

### Accept an Apple Pay payment

Create a ``BTApplePayClient`` with your client token or tokenization key. Check that Apple Pay is available with `isApplePaySupported`, then call `makePaymentRequest` to get a `PKPaymentRequest` populated with your Braintree Apple Pay configuration: `countryCode`, `currencyCode`, `merchantIdentifier` and `supportedNetworks`.

Add your own `paymentSummaryItems` to the request and present it with `PKPaymentAuthorizationController` or `PKPaymentAuthorizationViewController`. When the customer authorizes the payment, pass the resulting `PKPayment` to `tokenize` to get a ``BTApplePayCardNonce``, then send the nonce to your server.

```swift
import BraintreeApplePay
import PassKit

let applePayClient = BTApplePayClient(authorization: "<CLIENT_TOKEN_OR_TOKENIZATION_KEY>")

guard await applePayClient.isApplePaySupported() else {
    // Apple Pay is not available. Hide the Apple Pay button.
    return
}

do {
    let paymentRequest = try await applePayClient.makePaymentRequest()
    paymentRequest.paymentSummaryItems = [
        PKPaymentSummaryItem(label: "<MERCHANT_NAME>", amount: 10.00)
    ]

    // Present paymentRequest with PKPaymentAuthorizationController or PKPaymentAuthorizationViewController
} catch let error as BTApplePayError {
    // Handle Apple Pay errors, such as Apple Pay not enabled for your account
} catch {
    // Handle other errors, such as networking failures
}
```

In your `PKPaymentAuthorizationController` delegate, tokenize the authorized payment:

```swift
func paymentAuthorizationController(
    _ controller: PKPaymentAuthorizationController,
    didAuthorizePayment payment: PKPayment,
    handler completion: @escaping (PKPaymentAuthorizationResult) -> Void
) {
    Task {
        do {
            let nonce = try await applePayClient.tokenize(payment)
            // Send nonce.nonce to your server
            completion(PKPaymentAuthorizationResult(status: .success, errors: nil))
        } catch {
            completion(PKPaymentAuthorizationResult(status: .failure, errors: [error]))
        }
    }
}
```

Completion-handler versions of `isApplePaySupported`, `makePaymentRequest` and `tokenize` are also available.

## Topics

### Tokenizing Apple Pay payments

- ``BTApplePayClient``

### Handling results

- ``BTApplePayCardNonce``

### Handling errors

- ``BTApplePayError``
