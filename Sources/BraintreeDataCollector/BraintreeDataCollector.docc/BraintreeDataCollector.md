# ``BraintreeDataCollector``

Collect device data for fraud detection.

## Overview

`BraintreeDataCollector` is part of the Braintree iOS SDK. It depends on `BraintreeCore`; add both to your target.

### Collect device data

Create a ``BTDataCollector`` with your client token or tokenization key, then call `collectDeviceData` to get a device data string. Pass that string to your server with your transaction request, for example with `Transaction.sale`.

Call `collectDeviceData` as early as possible, such as at app launch. If that is too early, call it when the customer starts checkout.

```swift
import BraintreeDataCollector

let dataCollector = BTDataCollector(authorization: "<CLIENT_TOKEN_OR_TOKENIZATION_KEY>")

do {
    let deviceData = try await dataCollector.collectDeviceData()
    // Send deviceData to your server with your transaction request
} catch let error as BTDataCollectorError {
    // Handle data collector errors
} catch {
    // Handle other errors, such as networking failures
}
```

A completion-handler version of `collectDeviceData` is also available.

### Collect device data with high coverage

For markets that need high device data coverage, such as Predictions Market, use `collectDeviceDataOnSuccess` instead. Only proceed when it succeeds. If it throws an error, retry the call.

You can pass an optional risk correlation ID to associate with the collection. Use the returned string on your server, or in client-side requests such as PayPal, Venmo or Local Payment Methods.

```swift
import BraintreeDataCollector

let dataCollector = BTDataCollector(authorization: "<CLIENT_TOKEN_OR_TOKENIZATION_KEY>")

do {
    let deviceData = try await dataCollector.collectDeviceDataOnSuccess(
        riskCorrelationID: "<OPTIONAL_RISK_CORRELATION_ID>"
    )
    // Proceed and send deviceData to your server or include it in your client-side request
} catch let error as BTDataCollectorError {
    // Device data was not collected, such as a submit failure or timeout. Retry the call.
} catch {
    // Handle other errors, such as networking failures. Retry the call.
}
```

A completion-handler version of `collectDeviceDataOnSuccess` is also available.

### Get a client metadata ID

To get only the raw client metadata ID, call `clientMetadataID(_:)`. You can pass an optional pairing ID to associate with it, which must be 10-32 characters long. The method returns an empty string if the ID can't be generated.

This is not the correct format for device data when creating a transaction. Use `collectDeviceData` for that instead.

```swift
import BraintreeDataCollector

let dataCollector = BTDataCollector(authorization: "<CLIENT_TOKEN_OR_TOKENIZATION_KEY>")

let clientMetadataID = dataCollector.clientMetadataID("<OPTIONAL_PAIRING_ID>")
```

## Topics

### Collecting device data

- ``BTDataCollector``

### Handling errors

- ``BTDataCollectorError``
