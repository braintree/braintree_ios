# ``BraintreeSEPADirectDebit``

Accept SEPA Direct Debit payments.

## Overview

`BraintreeSEPADirectDebit` is part of the Braintree iOS SDK. It depends on `BraintreeCore`; add both to your target.

Before you begin, enable SEPA Direct Debit in the Braintree Control Panel.

### Accept a SEPA Direct Debit payment

Create a ``BTSEPADirectDebitClient`` with your client token or tokenization key, and a ``BTSEPADirectDebitRequest`` with the customer's account holder name, IBAN and customer ID. You can also set a billing address, a ``BTSEPADirectDebitMandateType``, a merchant account ID and a locale.

Call `tokenize` to present the SEPA mandate to the customer in a web authentication session. When the customer approves the mandate, you receive a ``BTSEPADirectDebitNonce``. Send the nonce to your server.

```swift
import BraintreeSEPADirectDebit

let sepaClient = BTSEPADirectDebitClient(authorization: "<CLIENT_TOKEN_OR_TOKENIZATION_KEY>")

let request = BTSEPADirectDebitRequest(
    accountHolderName: "<ACCOUNT_HOLDER_NAME>",
    iban: "<IBAN>",
    customerID: "<CUSTOMER_ID>"
)

do {
    let nonce = try await sepaClient.tokenize(request)
    // Send nonce.nonce to your server
} catch let error as BTSEPADirectDebitError where error == .webFlowCanceled {
    // The customer canceled the mandate approval
} catch {
    // Handle other errors, such as networking failures
}
```

A completion-handler version of `tokenize` is also available.

## Topics

### Tokenizing SEPA Direct Debit payments

- ``BTSEPADirectDebitClient``
- ``BTSEPADirectDebitRequest``
- ``BTSEPADirectDebitMandateType``

### Handling results

- ``BTSEPADirectDebitNonce``

### Handling errors

- ``BTSEPADirectDebitError``
