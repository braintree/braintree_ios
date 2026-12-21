import Foundation

///  Error codes associated with a client token.
public enum BTClientTokenError: Error, CustomNSError, LocalizedError, Equatable {

    /// Authorization fingerprint was not present or invalid.
    ///
    /// Error code `0`.
    case invalidAuthorizationFingerprint

    /// Config URL was missing or invalid.
    ///
    /// Error code `1`.
    case invalidConfigURL

    /// Invalid client token format.
    ///
    /// Error code `2`.
    case invalidFormat(String)

    /// Unsupported client token version.
    ///
    /// Error code `3`.
    case unsupportedVersion
    
    /// Failed decoding from Base64 or UTF8.
    ///
    /// Error code `4`.
    case failedDecoding(String)

    /// The error domain for ``BTClientTokenError``.
    public static var errorDomain: String {
        "com.braintreepayments.BTClientTokenErrorDomain"
    }

    /// The numeric error code for this error.
    public var errorCode: Int {
        switch self {
        case .invalidAuthorizationFingerprint:
            return 0
        case .invalidConfigURL:
            return 1
        case .invalidFormat:
            return 2
        case .unsupportedVersion:
            return 3
        case .failedDecoding:
            return 4
        }
    }
    
    // swiftlint:disable line_length
    /// A localized description of the error.
    public var errorDescription: String? {
        switch self {
        case .invalidAuthorizationFingerprint:
            return "Invalid client token. Please ensure your server is generating a valid Braintree ClientToken. Authorization fingerprint was not present or invalid."
        case .invalidConfigURL:
            return "Invalid client token: config URL was missing or invalid. Please ensure your server is generating a valid Braintree ClientToken."
        case .invalidFormat(let description):
            return "Invalid client token format. Please ensure your server is generating a valid Braintree ClientToken. \(description)"
        case .unsupportedVersion:
            return "Unsupported client token version. Please ensure your server is generating a valid Braintree ClientToken with a server-side SDK that is compatible with this version of Braintree iOS."
        case .failedDecoding(let description):
            return "Failed to decode client token. \(description)"
        }
    }
    // swiftlint:enable line_length
}
