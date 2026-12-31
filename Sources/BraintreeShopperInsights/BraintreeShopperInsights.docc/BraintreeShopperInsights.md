# ``BraintreeShopperInsights``

Get payment method recommendations for a shopper, and report which buttons you showed and which one they chose.

## Overview

`BraintreeShopperInsights` helps you decide which payment buttons to show, and in what order. Given a shopper's email or phone number, it tells you whether PayPal and Venmo are recommended for that shopper. You can then report which buttons you presented and which one the shopper selected, so Braintree can improve its recommendations.

Add `BraintreeShopperInsights` to your target alongside `BraintreeCore`. Use a client token to authorize the client.

### Get recommended payment methods

Create a ``BTShopperInsightsClient``, describe the shopper with a ``BTShopperInsightsRequest``, and call `getRecommendedPaymentMethods`. You receive a ``BTShopperInsightsResult`` that tells you which payment methods to show.

```swift
import BraintreeShopperInsights

let shopperInsightsClient = BTShopperInsightsClient(authorization: "<CLIENT_TOKEN>")

func fetchRecommendations() async {
    let request = BTShopperInsightsRequest(email: "shopper@example.com")

    do {
        let result = try await shopperInsightsClient.getRecommendedPaymentMethods(request: request)

        if result.isPayPalRecommended {
            // Show the PayPal button first
        }
        if result.isVenmoRecommended {
            // Show the Venmo button
        }
    } catch {
        // Fall back to your default button layout
    }
}
```

### Report button events

After you display payment buttons, or the shopper taps one, report it with the event methods on ``BTShopperInsightsClient`` (for example `sendPresentedEvent` and `sendSelectedEvent`). Use ``BTShopperInsightsButtonType`` to say which button the event is for.

## Topics

### Getting recommendations

- ``BTShopperInsightsClient``
- ``BTShopperInsightsRequest``
- ``BTShopperInsightsBuyerPhone``
- ``BTShopperInsightsResult``

### Reporting button events

- ``BTShopperInsightsButtonType``

### Handling errors

- ``BTShopperInsightsError``
