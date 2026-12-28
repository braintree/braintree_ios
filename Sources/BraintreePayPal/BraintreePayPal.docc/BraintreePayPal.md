# ``BraintreePayPal``

Accept PayPal Checkout and Vault payments.

## Overview

`BraintreePayPal` lets customers pay with PayPal. In the Checkout flow the customer approves a one-time payment. In the Vault flow the customer approves PayPal for future payments. Both flows return a payment method nonce that you send to your server.

Add `BraintreePayPal` to your target alongside `BraintreeCore`.

### Tokenize a PayPal account

Create a ``BTPayPalClient`` with your client token or tokenization key, describe the payment with a ``BTPayPalCheckoutRequest`` (or a ``BTPayPalVaultRequest`` for the Vault flow), and call `tokenize`. The customer completes the flow in a web authentication session. On success you receive a ``BTPayPalAccountNonce``; send its `nonce` to your server to create a transaction or vault the account.

```swift
import BraintreePayPal

let payPalClient = BTPayPalClient(authorization: "<CLIENT_TOKEN_OR_TOKENIZATION_KEY>")
let request = BTPayPalCheckoutRequest(amount: "10.00")

do {
    let payPalNonce = try await payPalClient.tokenize(request)
    // Send payPalNonce.nonce to your server
} catch let error as BTPayPalError {
    if error == .canceled {
        // The customer canceled the flow
    } else {
        // Handle other PayPal errors
    }
} catch {
    // Handle other errors, such as networking failures
}
```

A completion-handler version of `tokenize` is also available.

### Save PayPal for future payments

Use a ``BTPayPalVaultRequest`` with the same `tokenize` call to create a billing agreement. Pass `recurringBillingDetails` and `recurringBillingPlanType` for subscriptions and other recurring charges.

```swift
let vaultRequest = BTPayPalVaultRequest()
let payPalNonce = try await payPalClient.tokenize(vaultRequest)
```

### Use the PayPal app switch flow (beta)

To send customers to the PayPal app when it is installed, create the client with a universal link and set `enablePayPalAppSwitch` on the request. This feature is in beta and may change or be removed in future releases.

## Topics

### Starting a payment

- ``BTPayPalClient``
- ``BTPayPalCheckoutRequest``
- ``BTPayPalVaultRequest``

### Customizing the PayPal flow

- ``BTPayPalRequestIntent``
- ``BTPayPalRequestUserAction``
- ``BTPayPalRequestLandingPageType``
- ``BTPayPalLocaleCode``
- ``BTContactPreference``
- ``BTContactInformation``
- ``BTPayPalPhoneNumber``
- ``BTPayPalCampaign``

### Describing the order

- ``BTPayPalLineItem``
- ``BTPayPalLineItemKind``
- ``BTPayPalLineItemUPCType``
- ``BTAmountBreakdown``

### Setting up recurring billing

- ``BTPayPalRecurringBillingDetails``
- ``BTPayPalRecurringBillingPlanType``
- ``BTPayPalBillingCycle``
- ``BTPayPalBillingPricing``

### Handling results

- ``BTPayPalAccountNonce``
- ``BTPayPalCreditFinancing``
- ``BTPayPalCreditFinancingAmount``

### Handling errors

- ``BTPayPalError``
