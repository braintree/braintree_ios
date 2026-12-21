import Foundation

///  Error details associated with Braintree Data Collector.
public enum BTDataCollectorError: Int, Error, CustomNSError, LocalizedError, Equatable {

    /// Unknown error
    case unknown
    
    /// The request could not be serialized.
    case jsonSerializationFailure
    
    /// The device data could not be encoded.
    case encodingFailure

    /// Magnes SDK failed to submit device data.
    case callbackSubmitError

    /// Magnes SDK timed out while submitting device data.
    case callbackSubmitTimeout

    /// The error domain for `BTDataCollectorError`.
    public static var errorDomain: String {
        "com.braintreepayments.BTDataCollectorErrorDomain"
    }

    /// The numeric error code, which is the raw value of the error case.
    public var errorCode: Int {
        rawValue
    }

    /// A localized description of the error.
    public var errorDescription: String? {
        switch self {
        case .unknown:
            return "An unknown error occurred. Please contact support."

        case .jsonSerializationFailure:
            return "The request could not be serialized."

        case .encodingFailure:
            return "The device data could not be encoded."

        case .callbackSubmitError:
            return "Failed to submit device data."

        case .callbackSubmitTimeout:
            return "Timed out while submitting device data."
        }
    }
}
