# ``BraintreeThreeDSecure``

Authenticate cards with 3D Secure.

## Overview

`BraintreeThreeDSecure` adds 3D Secure 2 authentication to a card payment. The card issuer can approve the payment without interrupting the customer, or ask the customer to complete a challenge. A successful authentication returns a new card nonce that can shift liability for fraudulent chargebacks to the issuer.

Add `BraintreeThreeDSecure` to your target alongside `BraintreeCore` and `BraintreeCard`. Use a client token to authorize the client.

### Authenticate a card

First tokenize the card with `BraintreeCard`. Then create a ``BTThreeDSecureClient``, describe the transaction with a ``BTThreeDSecureRequest``, and call `start`. The request needs a ``BTThreeDSecureRequestDelegate``; call `next()` in its `onLookupComplete` method to continue the flow. On success you receive a ``BTThreeDSecureResult``; send the nonce of its `tokenizedCard` to your server.

```swift
import BraintreeThreeDSecure

class CheckoutViewController: UIViewController, BTThreeDSecureRequestDelegate {

    let threeDSecureClient = BTThreeDSecureClient(authorization: "<CLIENT_TOKEN>")

    func authenticate(cardNonce: String) async {
        let request = BTThreeDSecureRequest(amount: "10.00", nonce: cardNonce)
        request.threeDSecureRequestDelegate = self

        do {
            let result = try await threeDSecureClient.start(request)
            // Send result.tokenizedCard?.nonce to your server
        } catch let error as BTThreeDSecureError {
            if error == .canceled {
                // The customer canceled the challenge
            } else {
                // Handle other 3D Secure errors
            }
        } catch {
            // Handle other errors, such as networking failures
        }
    }

    func onLookupComplete(
        _ request: BTThreeDSecureRequest,
        lookupResult: BTThreeDSecureResult,
        next: @escaping () -> Void
    ) {
        // Optionally inspect the lookup result, then continue the flow
        next()
    }
}
```

A completion-handler version of `start` is also available.

### Check the result

Inspect `threeDSecureInfo` on the resulting card nonce to see whether liability shifted. The ``BTThreeDSecureResult`` also contains the ``BTThreeDSecureLookup`` with the details of the challenge.

### Improve approval rates

Send the issuer more context to increase the chance of a frictionless authentication. Pass a billing address with ``BTThreeDSecurePostalAddress``, extra transaction and account details with ``BTThreeDSecureAdditionalInformation``, or request an exemption with ``BTThreeDSecureRequestedExemptionType``.

### Customize the challenge

Match the challenge screens to your app with ``BTThreeDSecureV2UICustomization``, and pass it to the request as `v2UICustomization`.

## Topics

### Authenticating a card

- ``BTThreeDSecureClient``
- ``BTThreeDSecureRequest``
- ``BTThreeDSecureRequestDelegate``

### Providing cardholder and transaction details

- ``BTThreeDSecurePostalAddress``
- ``BTThreeDSecureAdditionalInformation``
- ``BTThreeDSecureAccountType``
- ``BTThreeDSecureShippingMethod``

### Configuring the challenge

- ``BTThreeDSecureRequestedExemptionType``
- ``BTThreeDSecureUIType``
- ``BTThreeDSecureRenderType``

### Customizing the challenge UI

- ``BTThreeDSecureV2UICustomization``
- ``BTThreeDSecureV2ButtonType``
- ``BTThreeDSecureV2BaseCustomization``
- ``BTThreeDSecureV2ButtonCustomization``
- ``BTThreeDSecureV2LabelCustomization``
- ``BTThreeDSecureV2TextBoxCustomization``
- ``BTThreeDSecureV2ToolbarCustomization``

### Handling results

- ``BTThreeDSecureResult``
- ``BTThreeDSecureLookup``

### Handling errors

- ``BTThreeDSecureError``
