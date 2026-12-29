import Foundation

/// Errors associated with 3D Secure.
public enum BTThreeDSecureError: Error, CustomNSError, LocalizedError, Equatable {

    /// An unknown error occurred.
    ///
    /// Error code `0`.
    case unknown

    /// 3D Secure failed during the backend card lookup phase. Retry the request.
    ///
    /// Error code `1`.
    case failedLookup([String: Any])

    /// 3D Secure failed during the user-facing authentication phase. Retry the request.
    ///
    /// Error code `2`.
    case failedAuthentication(String)

    /// 3D Secure was not configured correctly.
    ///
    /// Error code `3`.
    case configuration(String)
    
    /// A body was not returned from the API during the request.
    ///
    /// Error code `4`.
    case noBodyReturned

    /// The user canceled the 3DS 2 flow.
    ///
    /// Error code `5`.
    case canceled

    /// The API client was invalid or missing.
    ///
    /// Error code `6`.
    case invalidAPIClient

    /// The request could not be serialized.
    ///
    /// Error code `7`.
    case jsonSerializationFailure

    /// The `BTThreeDSecureClient` was deallocated before the request completed.
    ///
    /// Error code `8`.
    case deallocated

    /// 3D Secure was idle and exceeded the timeout limit.
    ///
    /// Error code `9`.
    case exceededTimeoutLimit

    /// The error domain for ``BTThreeDSecureError``.
    public static var errorDomain: String {
        "com.braintreepayments.BTThreeDSecureFlowErrorDomain"
    }

    /// The numeric error code for this error.
    public var errorCode: Int {
        switch self {
        case .unknown:
            return 0
        case .failedLookup:
            return 1
        case .failedAuthentication:
            return 2
        case .configuration:
            return 3
        case .noBodyReturned:
            return 4
        case .canceled:
            return 5
        case .invalidAPIClient:
            return 6
        case .jsonSerializationFailure:
            return 7
        case .deallocated:
            return 8
        case .exceededTimeoutLimit:
            return 9
        }
    }

    /// Additional details about the error, including its localized description.
    public var errorUserInfo: [String: Any] {
        switch self {
        case .unknown:
            return [NSLocalizedDescriptionKey: "An unknown error occurred. Please contact support."]
        case .failedLookup(let errorDictionary):
            return errorDictionary
        case .failedAuthentication(let description):
            return [NSLocalizedDescriptionKey: description]
        case .configuration(let description):
            return [NSLocalizedDescriptionKey: description]
        case .noBodyReturned:
            return [NSLocalizedDescriptionKey: "A body was not returned from the API during the request."]
        case .canceled:
            return [NSLocalizedDescriptionKey: "The user canceled the 3DS 2 flow."]
        case .invalidAPIClient:
            return [NSLocalizedDescriptionKey: "The BTAPIClient was invalid or missing."]
        case .jsonSerializationFailure:
            return [NSLocalizedDescriptionKey: "The request could not be serialized."]
        case .deallocated:
            return [NSLocalizedDescriptionKey: "BTThreeDSecureClient has been deallocated."]
        case .exceededTimeoutLimit:
            return [NSLocalizedDescriptionKey: "User exceeded timeout limit."]
        }
    }

    // MARK: - Equatable Conformance

    /// Two errors are equal when they have the same error code.
    public static func == (lhs: BTThreeDSecureError, rhs: BTThreeDSecureError) -> Bool {
        lhs.errorCode == rhs.errorCode
    }
}
