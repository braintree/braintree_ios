# ``BraintreeCard``

Tokenize credit and debit cards.

## Overview

`BraintreeCard` exchanges raw card details for a payment method nonce that you send to your server. Raw card data goes directly to Braintree and never touches your server.

Add `BraintreeCard` to your target alongside `BraintreeCore`.

### Tokenize a card

Create a ``BTCardClient`` with your client token or tokenization key, describe the card with a ``BTCard``, and call `tokenize`. On success you receive a ``BTCardNonce``; send its `nonce` to your server to create a transaction or vault the card.

```swift
import BraintreeCard

let cardClient = BTCardClient(authorization: "<CLIENT_TOKEN_OR_TOKENIZATION_KEY>")
let card = BTCard(
    number: "4111111111111111",
    expirationMonth: "12",
    expirationYear: "2030",
    cvv: "123"
)

do {
    let cardNonce = try await cardClient.tokenize(card)
    // Send cardNonce.nonce to your server
} catch let error as BTCardError {
    // Handle validation, integration and configuration errors
} catch {
    // Handle other errors, such as networking failures
}
```

A completion-handler version of `tokenize` is also available.

### Decide whether to run 3D Secure

Set `authenticationInsightRequested` (and a `merchantAccountID`) on the ``BTCard`` to receive a ``BTAuthenticationInsight`` on the nonce. Its `regulationEnvironment` helps you decide whether to authenticate with 3D Secure. After authentication, ``BTThreeDSecureInfo`` describes the result.

## Topics

### Tokenizing cards

- ``BTCardClient``
- ``BTCard``

### Handling results

- ``BTCardNonce``
- ``BTThreeDSecureInfo``
- ``BTAuthenticationInsight``

### Handling errors

- ``BTCardError``
