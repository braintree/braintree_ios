import Foundation

/// Errors associated with PayPal Messaging.
/// - Warning: This module is in beta. Its public API may change or be removed in future releases.
public enum BTPayPalMessagingError: Int, Error, CustomNSError, LocalizedError, Equatable {

    /// The Braintree configuration could not be fetched.
    ///
    /// Error code `0`.
    case fetchConfigurationFailed

    /// The PayPal client ID could not be found in the Braintree configuration.
    ///
    /// Error code `1`.
    case payPalClientIDNotFound

    /// The error domain for ``BTPayPalMessagingError``.
    public static var errorDomain: String {
        "com.braintreepayments.BTPayPalMessagingErrorDomain"
    }

    /// The numeric error code for this error.
    public var errorCode: Int {
        rawValue
    }

    /// A localized description of the error.
    public var errorDescription: String? {
        switch self {
        case .fetchConfigurationFailed:
            return "Failed to fetch Braintree configuration."
        case .payPalClientIDNotFound:
            return "Could not find PayPal client ID in Braintree configuration."
        }
    }
}
