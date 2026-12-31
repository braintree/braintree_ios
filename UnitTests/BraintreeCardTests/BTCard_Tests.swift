import Testing
@testable import BraintreeCard

@Suite("BTCard")
struct BTCard_Tests {

    // MARK: - Helpers

    /// The decoded pieces of a card's GraphQL tokenization payload.
    private struct GraphQLPayload {
        let params: [String: Any]
        let variables: [String: Any]
        let input: [String: Any]
        let creditCard: [String: Any]
        let options: [String: Any]

        init(card: BTCard) throws {
            params = try card.graphQLParameters().toDictionary()
            variables = try #require(params["variables"] as? [String: Any])
            input = try #require(variables["input"] as? [String: Any])
            creditCard = try #require(input["creditCard"] as? [String: Any])
            options = try #require(input["options"] as? [String: Any])
        }
    }

    private static let graphQLQuery = """
    mutation TokenizeCreditCard($input: TokenizeCreditCardInput!) {\
      tokenizeCreditCard(input: $input) {\
        token\
        creditCard {\
          brand\
          expirationMonth\
          expirationYear\
          cardholderName\
          last4\
          bin\
          binData {\
            prepaid\
            healthcare\
            debit\
            durbinRegulated\
            commercial\
            payroll\
            issuingBank\
            countryOfIssuance\
            productId\
          }\
        }\
      }\
    }
    """
    
    private static let graphQLQueryWithAuthInsightRequested = """
    mutation TokenizeCreditCard($input: TokenizeCreditCardInput!, $authenticationInsightInput: AuthenticationInsightInput!) {\
      tokenizeCreditCard(input: $input) {\
        token\
        creditCard {\
          brand\
          expirationMonth\
          expirationYear\
          cardholderName\
          last4\
          bin\
          binData {\
            prepaid\
            healthcare\
            debit\
            durbinRegulated\
            commercial\
            payroll\
            issuingBank\
            countryOfIssuance\
            productId\
          }\
        }\
        authenticationInsight(input: $authenticationInsightInput) {\
          customerAuthenticationRegulationEnvironment\
        }\
      }\
    }
    """

    // MARK: - Initialization

    @Test("init sets the card number, expiration, and cvv without optional parameters")
    func init_withoutOptionalParameters_setsProvidedValues() {
        let card = BTCard(
            number: "4111111111111111",
            expirationMonth: "12",
            expirationYear: "2038",
            cvv: "123"
        )

        #expect(card.number == "4111111111111111")
        #expect(card.expirationMonth == "12")
        #expect(card.expirationYear == "2038")
        #expect(card.postalCode == nil)
        #expect(card.cvv == "123")
    }

    // MARK: - graphQLParameters

    @Test("graphQLParameters includes every card and billing address field")
    func graphQLParameters_withAllParameters_setsAllParameters() throws {
        let card = BTCard(
            number: "4111111111111111",
            expirationMonth: "12",
            expirationYear: "2038",
            cvv: "123",
            postalCode: "11111",
            cardholderName: "Brian Tree",
            firstName: "Brian",
            lastName: "Tree",
            company: "Braintree",
            streetAddress: "123 Main St.",
            extendedAddress: "Apt 2",
            locality: "Chicago",
            region: "IL",
            countryName: "US",
            countryCodeAlpha2: "US",
            countryCodeAlpha3: "USA",
            countryCodeNumeric: "123",
            shouldValidate: true
        )

        let payload = try GraphQLPayload(card: card)
        let creditCard = payload.creditCard

        #expect(creditCard["number"] as? String == "4111111111111111")
        #expect(creditCard["expirationMonth"] as? String == "12")
        #expect(creditCard["expirationYear"] as? String == "2038")
        #expect(creditCard["cvv"] as? String == "123")
        #expect(creditCard["cardholderName"] as? String == "Brian Tree")

        let billing = try #require(creditCard["billingAddress"] as? [String: Any])
        #expect(billing["firstName"] as? String == "Brian")
        #expect(billing["lastName"] as? String == "Tree")
        #expect(billing["company"] as? String == "Braintree")
        #expect(billing["postalCode"] as? String == "11111")
        #expect(billing["streetAddress"] as? String == "123 Main St.")
        #expect(billing["extendedAddress"] as? String == "Apt 2")
        #expect(billing["locality"] as? String == "Chicago")
        #expect(billing["region"] as? String == "IL")
        #expect(billing["countryName"] as? String == "US")
        #expect(billing["countryCodeAlpha2"] as? String == "US")
        #expect(billing["countryCode"] as? String == "USA")
        #expect(billing["countryCodeNumeric"] as? String == "123")

        #expect(payload.options["validate"] as? Bool == card.shouldValidate)
    }

    @Test("graphQLParameters sends the validate option for the shouldValidate value", arguments: [true, false])
    func graphQLParameters_sendsValidateOption(shouldValidate: Bool) throws {
        let card = BTCard(
            number: "4111111111111111",
            expirationMonth: "12",
            expirationYear: "20",
            cvv: "123",
            postalCode: "94107",
            cardholderName: "Brian Tree",
            shouldValidate: shouldValidate
        )

        let payload = try GraphQLPayload(card: card)

        #expect(payload.options["validate"] as? Bool == shouldValidate)
        #expect(payload.params["query"] != nil)
    }

    @Test("graphQLParameters for a CVV-only card omits the number and cardholder name")
    func graphQLParameters_whenDoingCVVOnly_returnsOnlyCVV() throws {
        let card = BTCard(cvv: "321")

        let payload = try GraphQLPayload(card: card)

        #expect(payload.params["operationName"] as? String == "TokenizeCreditCard")
        #expect(payload.params["query"] != nil)
        #expect(payload.creditCard["cvv"] as? String == "321")
        #expect(payload.creditCard["number"] == nil)
        #expect(payload.creditCard["cardholderName"] == nil)

        let billing = payload.creditCard["billingAddress"] as? [String: Any]
        #expect(billing?["firstName"] == nil)

        #expect(payload.options["validate"] as? Bool == false)
    }

    @Test("graphQLParameters for an expiry and CVV card omits the number")
    func graphQLParameters_whenDoingExpiryAndCVVOnly_omitsNumberFromPayload() throws {
        let card = BTCard(expirationMonth: "12", expirationYear: "2038", cvv: "321")

        let payload = try GraphQLPayload(card: card)

        #expect(payload.creditCard["number"] == nil)
        #expect(payload.creditCard["expirationMonth"] as? String == "12")
        #expect(payload.creditCard["expirationYear"] as? String == "2038")
        #expect(payload.creditCard["cvv"] as? String == "321")
        #expect(payload.options["validate"] as? Bool == false)
    }

    // MARK: - graphQLParameters: authentication insight

    @Test("graphQLParameters requests authentication insight when requested and a merchant account ID is present")
    func graphQLParameters_whenAuthInsightRequested_andMerchantAccountIDIsPresent_requestsAuthInsight() throws {
        let card = BTCard(
            number: "5111111111111111",
            expirationMonth: "12",
            expirationYear: "2038",
            cvv: "1234",
            authenticationInsightRequested: true,
            merchantAccountID: "some id"
        )

        let payload = try GraphQLPayload(card: card)

        #expect(payload.params["query"] as? String == Self.graphQLQueryWithAuthInsightRequested)
        #expect(payload.creditCard["number"] as? String == "5111111111111111")
        #expect(payload.options["validate"] as? Bool == false)

        let authInsightInput = try #require(payload.variables["authenticationInsightInput"] as? [String: Any])
        #expect(authInsightInput["merchantAccountId"] as? String == "some id")

        let billing = payload.creditCard["billingAddress"] as? [String: Any]
        #expect(billing?["firstName"] == nil)
        #expect(payload.creditCard["cardholderName"] == nil)
    }

    @Test("graphQLParameters does not request authentication insight when it is not requested", arguments: ["some id", nil] as [String?])
    func graphQLParameters_whenAuthInsightNotRequested_doesNotRequestAuthInsight(merchantAccountID: String?) throws {
        let card = BTCard(
            number: "6111111111111111",
            expirationMonth: "12",
            expirationYear: "2038",
            cvv: "1234",
            authenticationInsightRequested: false,
            merchantAccountID: merchantAccountID
        )

        let payload = try GraphQLPayload(card: card)

        #expect(payload.params["operationName"] as? String == "TokenizeCreditCard")
        #expect(payload.params["query"] as? String == Self.graphQLQuery)
        #expect(payload.creditCard["number"] as? String == "6111111111111111")
        #expect(payload.options["validate"] as? Bool == false)
        #expect(payload.variables["authenticationInsightInput"] == nil)
        #expect(payload.input["authenticationInsightInput"] == nil)
    }

    @Test("graphQLParameters requests authentication insight without a merchant account ID when requested")
    func graphQLParameters_whenAuthInsightRequested_andMerchantAccountIDIsNil_requestsAuthInsight() throws {
        let card = BTCard(
            number: "7111111111111111",
            expirationMonth: "12",
            expirationYear: "2038",
            cvv: "1234",
            authenticationInsightRequested: true,
            merchantAccountID: nil
        )

        let payload = try GraphQLPayload(card: card)

        #expect(payload.params["operationName"] as? String == "TokenizeCreditCard")
        #expect(payload.params["query"] as? String == Self.graphQLQueryWithAuthInsightRequested)
        #expect(payload.creditCard["number"] as? String == "7111111111111111")
        #expect(payload.options["validate"] as? Bool == false)
    }
}
