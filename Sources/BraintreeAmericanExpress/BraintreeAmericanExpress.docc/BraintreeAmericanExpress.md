# ``BraintreeAmericanExpress``

Retrieve American Express rewards balances.

## Overview

`BraintreeAmericanExpress` is part of the Braintree iOS SDK. It depends on `BraintreeCore`; add both to your target.

### Get a rewards balance

Create a ``BTAmericanExpressClient`` with your client token or tokenization key, then call `getRewardsBalance` with the card's payment method nonce and a currency ISO code. On success you receive a ``BTAmericanExpressRewardsBalance``.

If the card is ineligible or has insufficient points, the returned balance has `errorCode` and `errorMessage` set.

```swift
import BraintreeAmericanExpress

let amexClient = BTAmericanExpressClient(authorization: "<CLIENT_TOKEN_OR_TOKENIZATION_KEY>")

do {
    let rewardsBalance = try await amexClient.getRewardsBalance(
        forNonce: "<CARD_NONCE>",
        currencyISOCode: "USD"
    )

    if let errorMessage = rewardsBalance.errorMessage {
        // The card is ineligible or has insufficient points
    } else {
        // Use rewardsBalance.rewardsAmount, rewardsBalance.rewardsUnit and rewardsBalance.currencyAmount
    }
} catch let error as BTAmericanExpressError {
    // Handle American Express errors, such as missing rewards data
} catch {
    // Handle other errors, such as networking failures
}
```

A completion-handler version of `getRewardsBalance` is also available.

## Topics

### Looking up rewards

- ``BTAmericanExpressClient``

### Handling results

- ``BTAmericanExpressRewardsBalance``

### Handling errors

- ``BTAmericanExpressError``
