import Foundation

/// Errors associated with Shopper Insights.
public enum BTShopperInsightsError: Int, Error, CustomNSError, LocalizedError, Equatable {

    /// The payment method request returned no body and no error.
    ///
    /// Error code `0`.
    case emptyBodyReturned

    /// The authorization is invalid. Shopper Insights can only be used with a client token.
    ///
    /// Error code `1`.
    case invalidAuthorization

    /// The error domain for ``BTShopperInsightsError``.
    public static var errorDomain: String {
        "com.braintreepayments.BTShopperInsightsErrorDomain"
    }

    /// The numeric error code for this error.
    public var errorCode: Int {
        rawValue
    }

    /// A localized description of the error.
    public var errorDescription: String? {
        switch self {
        case .emptyBodyReturned:
            return "An empty body was returned from the Eligible Payments API during the request."
        case .invalidAuthorization:
            return "Invalid authorization. This feature can only be used with a client token."
        }
    }
}
