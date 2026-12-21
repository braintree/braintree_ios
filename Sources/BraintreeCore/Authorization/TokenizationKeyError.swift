import Foundation

///  Error codes associated with a Tokenization Key.
public enum TokenizationKeyError: Int, Error, CustomNSError, LocalizedError, Equatable {

    /// The tokenization key provided was invalid.
    ///
    /// Error code `0`.
    case invalid

    /// The error domain for ``TokenizationKeyError``.
    public static var errorDomain: String {
        "com.braintreepayments.BTTokenizationKeyErrorDomain"
    }

    /// The numeric error code for this error.
    public var errorCode: Int {
        rawValue
    }
    
    /// A localized description of the error.
    public var errorDescription: String? {
        switch self {
        case .invalid:
            return "Invalid tokenization key. Please ensure your server is generating a valid Braintree Tokenization Key."
        }
    }
}
