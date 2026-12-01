# ``BraintreeCard/BTCard``

## Topics

### Creating a card

- ``init(number:expirationMonth:expirationYear:cvv:postalCode:cardholderName:firstName:lastName:company:streetAddress:extendedAddress:locality:region:countryName:countryCodeAlpha2:countryCodeAlpha3:countryCodeNumeric:shouldValidate:authenticationInsightRequested:merchantAccountID:)``

### Updating a vaulted card

- ``init(expirationMonth:expirationYear:cvv:)``
- ``init(cvv:)``

### Collecting card details with CardFields

- ``init(cardholderName:firstName:lastName:company:postalCode:streetAddress:extendedAddress:locality:region:countryName:countryCodeAlpha2:countryCodeAlpha3:countryCodeNumeric:shouldValidate:authenticationInsightRequested:merchantAccountID:)``
- ``merging(cardNumber:expirationMonth:expirationYear:cvv:)``
