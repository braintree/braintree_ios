import Foundation

/// Errors associated with PayPal.
public enum BTPayPalError: Error, CustomNSError, LocalizedError, Equatable {

    /// PayPal is disabled in the Braintree configuration.
    ///
    /// Error code `0`.
    case disabled

    /// The payment flow was canceled, typically by the user exiting the flow early.
    ///
    /// Error code `1`.
    case canceled

    /// The Braintree configuration could not be fetched.
    ///
    /// Error code `2`.
    case fetchConfigurationFailed

    /// An HTTP POST request returned an error.
    ///
    /// Error code `3`.
    case httpPostRequestError([String: Any])

    /// The web approval URL, web redirect URL or PayPal native app approval URL is invalid.
    ///
    /// Error code `4`.
    case invalidURL(String)

    /// The `ASWebAuthenticationSession` URL is invalid.
    ///
    /// Error code `5`.
    case asWebAuthenticationSessionURLInvalid(String)

    /// The URL action did not contain a valid URL.
    ///
    /// Error code `6`.
    case invalidURLAction

    /// A `BTPayPalAccountNonce` could not be created from the response.
    ///
    /// Error code `7`.
    case failedToCreateNonce
    
    /// `ASWebAuthenticationSession` failed with an underlying error.
    ///
    /// Error code `8`.
    case webSessionError(Error)

    /// The `BTPayPalClient` was deallocated before the request completed.
    ///
    /// Error code `9`.
    case deallocated

    /// The app switch return URL did not contain the cancel or success path.
    ///
    /// Error code `10`.
    case appSwitchReturnURLPathInvalid

    /// The app switch to the PayPal app could not complete.
    ///
    /// Error code `11`.
    case appSwitchFailed

    /// The billing agreement (BA) token is missing for the app switch.
    ///
    /// Error code `12`.
    case missingBAToken

    /// The PayPal request is missing or invalid.
    ///
    /// Error code `13`.
    case missingPayPalRequest
    
    /// The express checkout (EC) token is missing for the app switch.
    ///
    /// Error code `14`.
    case missingECToken

    /// The background task wrapping the return-URL tokenization request expired.
    ///
    /// Error code `15`.
    case returnBackgroundTaskExpired

    /// The error domain for ``BTPayPalError``.
    public static var errorDomain: String {
        "com.braintreepayments.BTPayPalErrorDomain"
    }

    /// The numeric error code for this error.
    public var errorCode: Int {
        switch self {
        case .disabled:
            return 0
        case .canceled:
            return 1
        case .fetchConfigurationFailed:
            return 2
        case .httpPostRequestError:
            return 3
        case .invalidURL:
            return 4
        case .asWebAuthenticationSessionURLInvalid:
            return 5
        case .invalidURLAction:
            return 6
        case .failedToCreateNonce:
            return 7
        case .webSessionError:
            return 8
        case .deallocated:
            return 9
        case .appSwitchReturnURLPathInvalid:
            return 10
        case .appSwitchFailed:
            return 11
        case .missingBAToken:
            return 12
        case .missingPayPalRequest:
            return 13
        case .missingECToken:
            return 14
        case .returnBackgroundTaskExpired:
            return 15
        }
    }

    /// A localized description of the error.
    public var errorDescription: String? {
        switch self {
        case .disabled:
            return "PayPal is not enabled for this merchant. Enable PayPal for this merchant in the Braintree Control Panel."
        case .canceled:
            return "PayPal flow was canceled by the user."
        case .fetchConfigurationFailed:
            return "Failed to fetch Braintree configuration."
        case .httpPostRequestError(let error):
            return "HTTP POST request failed with \(error)."
        case .invalidURL(let error):
            return "An error occurred with retrieving a PayPal URL: \(error)"
        case .asWebAuthenticationSessionURLInvalid(let scheme):
            return "Attempted to open an invalid URL in ASWebAuthenticationSession: \(scheme)://. Try again or contact Braintree Support."
        case .invalidURLAction:
            return "The URL action did not contain a valid URL."
        case .failedToCreateNonce:
            // swiftlint:disable line_length
            return "Unable to create BTPayPalAccountNonce. Either body did not contain paypalAccounts array or contents could not be parsed."
            // swiftlint:enable line_length
        case .webSessionError(let error):
            return "ASWebAuthenticationSession failed with \(error.localizedDescription)"
        case .deallocated:
            return "BTPayPalClient has been deallocated."
        case .appSwitchReturnURLPathInvalid:
            return "The App Switch return URL did not contain the cancel or success path."
        case .appSwitchFailed:
            return "UIApplication failed to perform app switch to PayPal."
        case .missingBAToken:
            return "Missing BA Token for PayPal App Switch."
        case .missingPayPalRequest:
            return "The PayPal Request was missing or invalid."
        case .missingECToken:
            return "Missing EC Token for PayPal App Switch."
        case .returnBackgroundTaskExpired:
            // swiftlint:disable line_length
            return "The PayPal tokenization request did not finish before the app's background execution time expired. The app was backgrounded for too long after returning from PayPal."
            // swiftlint:enable line_length
        }
    }

    // MARK: - Equatable Conformance

    /// Two errors are equal when they have the same error code.
    public static func == (lhs: BTPayPalError, rhs: BTPayPalError) -> Bool {
        lhs.errorCode == rhs.errorCode
    }
}
