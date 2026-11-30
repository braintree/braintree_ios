# ``BraintreeCore``

The foundation of the Braintree iOS SDK. Every payment module builds on it.

## Overview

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
