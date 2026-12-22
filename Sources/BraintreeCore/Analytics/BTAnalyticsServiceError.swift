import Foundation

/// Errors associated with the analytics service.
public enum BTAnalyticsServiceError: Int, Error, CustomNSError, LocalizedError, Equatable {

    /// The API client does not have a client token or tokenization key.
    ///
    /// Error code `0`.
    case invalidAPIClient

    /// The error domain for ``BTAnalyticsServiceError``.
    public static var errorDomain: String {
        "com.braintreepayments.BTAnalyticsServiceErrorDomain"
    }

    /// The numeric error code for this error.
    public var errorCode: Int {
        rawValue
    }

    /// A localized description of the error.
    public var errorDescription: String? {
        switch self {
        case .invalidAPIClient:
            return "API client must have client token or tokenization key"
        }
    }
}
