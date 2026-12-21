import Foundation

/// Errors associated with Apple Pay.
public enum BTApplePayError: Int, Error, CustomNSError, LocalizedError, Equatable {

    /// Unknown error.
    ///
    /// Error code `0`.
    case unknown

    /// Apple Pay is disabled in the Braintree Control Panel.
    ///
    /// Error code `1`.
    case unsupported

    /// No Apple Pay card data was returned.
    ///
    /// Error code `2`.
    case noApplePayCardsReturned

    /// Unable to create a ``BTApplePayCardNonce``.
    ///
    /// Error code `3`.
    case failedToCreateNonce

    /// The error domain for ``BTApplePayError``.
    public static var errorDomain: String {
        "com.braintreepayments.BTApplePayErrorDomain"
    }

    /// The numeric error code for this error.
    public var errorCode: Int {
        rawValue
    }

    /// A localized description of the error.
    public var errorDescription: String? {
        switch self {
        case .unknown:
            return ""
        case .unsupported:
            // swiftlint:disable line_length
            return "Apple Pay is not enabled for this merchant. Please ensure that Apple Pay is enabled in the control panel and then try saving an Apple Pay payment method again."
            // swiftlint:enable line_length
        case .noApplePayCardsReturned:
            return "No Apple Pay Card data was returned. Please contact support."
        case .failedToCreateNonce:
            return "Unable to create BTApplePayCardNonce. Either body did not contain applePayCards data or contents could not be parsed."
        }
    }
}
