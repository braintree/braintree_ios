import Foundation

/// Errors associated with `BTAPIClient`.
public enum BTAPIClientError: Error, CustomNSError, LocalizedError, Equatable {

    /// The configuration could not be fetched.
    ///
    /// Error code `0`.
    case configurationUnavailable

    /// The operation requires a client token, but a tokenization key was provided.
    ///
    /// Error code `1`.
    case notAuthorized

    /// The `BTAPIClient` was deallocated before the request completed.
    ///
    /// Error code `2`.
    case deallocated
    
    /// Failed to base64 encode an authorizationFingerprint or tokenizationKey, when used as a cacheKey.
    ///
    /// Error code `3`.
    case failedBase64Encoding
    
    /// The authorization string is neither a valid client token nor a valid tokenization key.
    ///
    /// Error code `4`.
    case invalidAuthorization(String)

    /// The error domain for ``BTAPIClientError``.
    public static var errorDomain: String {
        "com.braintreepayments.BTAPIClientErrorDomain"
    }

    /// The numeric error code for this error.
    public var errorCode: Int {
        switch self {
        case .configurationUnavailable:
            return 0
        case .notAuthorized:
            return 1
        case .deallocated:
            return 2
        case .failedBase64Encoding:
            return 3
        case .invalidAuthorization:
            return 4
        }
    }

    /// A localized description of the error.
    public var errorDescription: String? {
        switch self {
        case .configurationUnavailable:
            return "The operation couldn’t be completed. Unable to fetch remote configuration from Braintree API at this time."

        case .notAuthorized:
            return "Cannot fetch payment method nonces with a tokenization key. This endpoint requires a client token for authorization."

        case .deallocated:
            return "BTAPIClient has been deallocated."
            
        case .failedBase64Encoding:
            return "Unable to base64 encode the authorization string."
            
        case .invalidAuthorization(let authorization):
            return "Invalid authorization provided: \(authorization). See https://developer.paypal.com/braintree/docs/guides/client-sdk/setup/ios/v6#initialization for more info."
        }
    }
}
