import Foundation

/// Errors that can occur when tokenizing a card.
public enum BTCardError: Error, CustomNSError, LocalizedError, Equatable {

    /// 0. Unknown error
    case unknown

    /// 1. Braintree SDK is integrated incorrectly
    case integration

    /// 2. Customer provided invalid input
    case customerInputInvalid([String: Any])

    /// 3. Card already exists as a saved payment method
    case cardAlreadyExists([String: Any])
    
    /// 4. Failed to fetch Braintree configuration
    case fetchConfigurationFailed

    /// The error domain for `BTCardError`.
    public static var errorDomain: String {
        "com.braintreepayments.BTCardClientErrorDomain"
    }

    /// The numeric code for the error, matching the number in each case's description.
    public var errorCode: Int {
        switch self {
        case .unknown:
            return 0
        case .integration:
            return 1
        case .customerInputInvalid:
            return 2
        case .cardAlreadyExists:
            return 3
        case .fetchConfigurationFailed:
            return 4
        }
    }

    // swiftlint:disable line_length
    /// The user info dictionary for the error. For `customerInputInvalid` and `cardAlreadyExists`, this contains the validation details returned by Braintree.
    public var errorUserInfo: [String: Any] {
        switch self {
        case .unknown:
            return [NSLocalizedDescriptionKey: "An unknown error occurred. Please contact support."]
        case .integration:
            return [NSLocalizedDescriptionKey: "BTCardClient tokenization failed because a merchant account ID is required when authenticationInsightRequested is true."]
        case .customerInputInvalid(let errorDictionary):
            return errorDictionary
        case .cardAlreadyExists(let errorDictionary):
            return errorDictionary
        case .fetchConfigurationFailed:
            return [NSLocalizedDescriptionKey: "Failed to fetch Braintree configuration."]
        }
    }
    // swiftlint:enable line_length

    // MARK: - Equatable Conformance

    /// Two `BTCardError` values are equal when their error codes match; associated values are ignored.
    public static func == (lhs: BTCardError, rhs: BTCardError) -> Bool {
        lhs.errorCode == rhs.errorCode
    }
}
