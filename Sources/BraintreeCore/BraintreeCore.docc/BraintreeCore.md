# ``BraintreeCore``

The foundation of the Braintree iOS SDK. Every payment module builds on it.

## Overview

`BraintreeCore` provides what every payment module needs: authorization with a client token or tokenization key, networking, configuration, analytics and the shared result and error types. Most of it is internal plumbing: you pass your authorization string to a payment module's client, and that client handles the rest. The types you use directly are ``BTAppContextSwitcher`` for returning from app switches and the shared result and error types.

The SDK is split into modules. Add `BraintreeCore` plus the modules for the payment methods you support.

| Module | Purpose |
|---|---|
| `BraintreeCore` | API client, authorization and shared types |
| `BraintreeCard` | Card tokenization |
| `BraintreePayPal` | PayPal Checkout and Vault |
| `BraintreeVenmo` | Venmo |
| `BraintreeApplePay` | Apple Pay |
| `BraintreeLocalPayment` | Local payment methods |
| `BraintreeSEPADirectDebit` | SEPA Direct Debit |
| `BraintreeAmericanExpress` | American Express rewards balance |
| `BraintreeThreeDSecure` | 3D Secure authentication |
| `BraintreeDataCollector` | Device data for fraud detection |
| `BraintreeUIComponents` | Payment buttons and card fields |
| `BraintreePayPalMessaging` | PayPal messaging |
| `BraintreeShopperInsights` | Shopper insights |

### Handle app switch returns

Modules that leave your app to complete a payment, such as PayPal and Venmo, register with ``BTAppContextSwitcher``. Forward the URL your app receives when the customer returns so the SDK can finish the flow.

```swift
import BraintreeCore

// In your SceneDelegate
func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    guard let urlContext = URLContexts.first else { return }
    BTAppContextSwitcher.sharedInstance.handleOpenURL(context: urlContext)
}
```

### Handle errors

Errors thrown by the SDK are `BT`-prefixed enums that conform to `LocalizedError` and `CustomNSError`. Core errors cover invalid authorization (``BTClientTokenError``, ``TokenizationKeyError``, ``BTAPIClientError``) and networking (``BTHTTPError``).

```swift
do {
    let nonce = try await cardClient.tokenize(card) // any payment module client
    // Send nonce.nonce to your server
} catch let error as BTHTTPError {
    // Handle networking failures
} catch let error as BTAPIClientError {
    // Handle authorization and configuration failures
} catch {
    // Handle other errors
}
```

## Topics

### Returning from app switches

- ``BTAppContextSwitcher``

### Handling payment method results

- ``BTPaymentMethodNonce``
- ``BTBinData``
- ``BTCardNetwork``
- ``BTPostalAddress``

### Handling errors

- ``BTAPIClientError``
- ``BTClientTokenError``
- ``TokenizationKeyError``
- ``BTHTTPError``
- ``BTJSONError``
- ``BTAnalyticsServiceError``

### Internal use

These types are intended for use by Braintree modules, not merchant integrations.

- ``BTAPIClient``
- ``BTGraphQLEncodableBody``
