import Foundation

/// Error codes associated with BTHTTP
public enum BTHTTPError: Error, CustomNSError, LocalizedError, Equatable {

    /// Unknown error (reserved).
    ///
    /// Error code `0`.
    case unknown

    /// The response had a Content-Type header that is not supported.
    ///
    /// Error code `1`.
    case responseContentTypeNotAcceptable([String: Any])

    /// The response was a 4xx error, e.g. 422, indicating a problem with the client's request.
    ///
    /// Error code `2`.
    case clientError([String: Any])

    /// The response was a 5xx server error.
    ///
    /// Error code `3`.
    case serverError([String: Any])

    /// The BTHTTP instance was missing a base URL.
    ///
    /// Error code `4`.
    case missingBaseURL([String: Any])

    /// The response was a 429, indicating a rate limiting error.
    ///
    /// Error code `5`.
    case rateLimitError([String: Any])

    /// The data object was unexpectedly nil.
    ///
    /// Error code `6`.
    case dataNotFound

    /// The HTTP response could not be created or is invalid.
    ///
    /// Error code `7`.
    case httpResponseInvalid

    /// The URL string is either malformed or invalid.
    ///
    /// Error code `8`.
    case urlStringInvalid

    /// The client API URL is either malformed or invalid.
    ///
    /// Error code `9`.
    case clientApiURLInvalid

    /// The authorization fingerprint is invalid.
    ///
    /// Error code `10`.
    case invalidAuthorizationFingerprint
    
    /// Failed to convert `Encodable` type to `[String: Any]` dictionary.
    ///
    /// Error code `11`.
    case serializationError(String)

    /// Deallocated HTTPClient.
    ///
    /// Error code `12`.
    case deallocated(String)

    /// The error domain for ``BTHTTPError``.
    public static var errorDomain: String {
        BTCoreConstants.httpErrorDomain
    }

    /// The numeric error code for this error.
    public var errorCode: Int {
        switch self {
        case .unknown:
            return 0
        case .responseContentTypeNotAcceptable:
            return 1
        case .clientError:
            return 2
        case .serverError:
            return 3
        case .missingBaseURL:
            return 4
        case .rateLimitError:
            return 5
        case .dataNotFound:
            return 6
        case .httpResponseInvalid:
            return 7
        case .urlStringInvalid:
            return 8
        case .clientApiURLInvalid:
            return 9
        case .invalidAuthorizationFingerprint:
            return 10
        case .serializationError:
            return 11
        case .deallocated:
            return 12
        }
    }

    public var errorUserInfo: [String: Any] {
        switch self {
        case .unknown:
            return [NSLocalizedDescriptionKey: "An unexpected error occurred with the HTTP request."]
        case .responseContentTypeNotAcceptable(let errorDictionary):
            return ["Response content type not accepted with properties": errorDictionary]
        case .clientError(let errorDictionary):
            return errorDictionary
        case .serverError(let errorDictionary):
            return errorDictionary
        case .missingBaseURL(let errorDictionary):
            return ["Base URL constructed with invalid properties": errorDictionary]
        case .rateLimitError(let errorDictionary):
            return errorDictionary
        case .dataNotFound:
            return [NSLocalizedDescriptionKey: "Data unexpectedly nil."]
        case .httpResponseInvalid:
            return [NSLocalizedDescriptionKey: "Unable to create HTTPURLResponse from response data."]
        case .urlStringInvalid:
            return [NSLocalizedDescriptionKey: "The URL absolute string is malformed or invalid."]
        case .clientApiURLInvalid:
            return [NSLocalizedDescriptionKey: "Client API URL is not a valid URL."]
        case .invalidAuthorizationFingerprint:
            return [NSLocalizedDescriptionKey: "BTClientToken contained a nil or empty authorizationFingerprint."]
        case .serializationError(let errorDescription):
            return [NSLocalizedDescriptionKey: errorDescription]
        case .deallocated(let httpType):
            return [NSLocalizedDescriptionKey: "\(httpType) has been deallocated."]
        }
    }

    // MARK: - Equatable Conformance

    /// Two errors are equal when they have the same error code.
    public static func == (lhs: BTHTTPError, rhs: BTHTTPError) -> Bool {
        lhs.errorCode == rhs.errorCode
    }
}
