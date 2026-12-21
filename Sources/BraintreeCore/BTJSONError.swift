import Foundation

/// Errors thrown when reading or parsing JSON with `BTJSON`.
public enum BTJSONError: Error, CustomNSError, LocalizedError, Equatable {

    /// `JSONSerialization` failed to parse the data.
    ///
    /// Error code `0`.
    case jsonSerializationFailure
    
    /// Attempted to index into a value that is not an array.
    ///
    /// Error code `1`.
    case indexInvalid(Int)
    
    /// Attempted to index into a value that is not a dictionary.
    ///
    /// Error code `2`.
    case keyInvalid(String)
    
    /// The error domain for ``BTJSONError``.
    public static var errorDomain: String {
        "com.braintreepayments.BTJSONErrorDomain"
    }
    
    /// The numeric error code for this error.
    public var errorCode: Int {
        switch self {
        case .jsonSerializationFailure:
            return 0
        case .indexInvalid:
            return 1
        case .keyInvalid:
            return 2
        }
    }
    
    /// A localized description of the error.
    public var errorDescription: String? {
        switch self {
        case .jsonSerializationFailure:
            return "Failed to serialize JSON data in initilizer"
        case .indexInvalid(let index):
            return "Attempted to index into a value that is not an array using index \(index)"
        case .keyInvalid(let key):
            return "Attempted to index into a value that is not a dictionary using key \(key)"
        }
    }
}
