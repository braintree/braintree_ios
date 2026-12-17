import Foundation

///  Error details associated with American Express.
public enum BTAmericanExpressError: Int, Error, CustomNSError, LocalizedError, Equatable {

    /// Unknown error.
    ///
    /// Error code `0`.
    case unknown

    /// An API response was received with missing rewards data.
    ///
    /// Error code `1`.
    case noRewardsData

    /// The `BTAmericanExpressClient` was deallocated before the request completed.
    ///
    /// Error code `2`.
    case deallocated

    /// The error domain for ``BTAmericanExpressError``.
    public static var errorDomain: String {
        "com.braintreepayments.BTAmericanExpressErrorDomain"
    }
    
    /// The error code, equal to the case's raw value.
    public var errorCode: Int {
        rawValue
    }

    /// A localized description of the error.
    public var errorDescription: String? {
        switch self {
        case .unknown:
            return "An unknown error occurred. Please contact support."

        case .noRewardsData:
            return "No American Express Rewards data was returned. Please contact support."

        case .deallocated:
            return "BTAmericanExpressClient has been deallocated."
        }
    }
}
