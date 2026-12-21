import Foundation

///  Error details associated with Braintree Data Collector.
public enum BTDataCollectorError: Int, Error, CustomNSError, LocalizedError, Equatable {

    /// Unknown error.
    ///
    /// Error code `0`.
    case unknown

    /// The request could not be serialized.
    ///
    /// Error code `1`.
    case jsonSerializationFailure

    /// The device data could not be encoded.
    ///
    /// Error code `2`.
    case encodingFailure

    /// Magnes SDK failed to submit device data.
    ///
    /// Error code `3`.
    case callbackSubmitError

    /// Magnes SDK timed out while submitting device data.
    ///
    /// Error code `4`.
    case callbackSubmitTimeout

    /// The error domain for ``BTDataCollectorError``.
    public static var errorDomain: String {
        "com.braintreepayments.BTDataCollectorErrorDomain"
    }

    /// The numeric error code for this error.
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
