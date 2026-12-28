import Foundation

/// Errors associated with local payments.
public enum BTLocalPaymentError: Error, CustomNSError, LocalizedError, Equatable {

    /// Unknown error.
    ///
    /// Error code `0`.
    case unknown

    /// Local Payments are disabled in the Braintree configuration.
    ///
    /// Error code `1`.
    case disabled

    /// `UIApplication` failed to switch to the browser.
    ///
    /// Error code `2`.
    case appSwitchFailed

    /// The Braintree SDK is integrated incorrectly, such as a `nil` `localPaymentFlowDelegate` on the ``BTLocalPaymentRequest``.
    ///
    /// Error code `3`.
    case integration

    /// No payment flow account data was returned.
    ///
    /// Error code `4`.
    case noAccountData

    /// The payment flow was canceled, typically by the customer exiting early from the flow. The associated value is the payment type.
    ///
    /// Error code `5`.
    case canceled(String)

    /// The account response is missing a nonce value.
    ///
    /// Error code `6`.
    case failedToCreateNonce

    /// Failed to fetch the Braintree configuration.
    ///
    /// Error code `7`.
    case fetchConfigurationFailed

    /// No URL was found to display for payment authorization.
    ///
    /// Error code `8`.
    case missingRedirectURL

    /// No URL was returned by the `ASWebAuthenticationSession` completion callback.
    ///
    /// Error code `9`.
    case missingReturnURL

    /// The `ASWebAuthenticationSession` failed. The associated value is the underlying error.
    ///
    /// Error code `10`.
    case webSessionError(Error)

    /// The error domain for ``BTLocalPaymentError``.
    public static var errorDomain = "com.braintreepayments.BTLocalPaymentErrorDomain"

    /// The numeric error code for this error.
    public var errorCode: Int {
        switch self {
        case .unknown:
            return 0
        case .disabled:
            return 1
        case .appSwitchFailed:
            return 2
        case .integration:
            return 3
        case .noAccountData:
            return 4
        case .canceled:
            return 5
        case .failedToCreateNonce:
            return 6
        case .fetchConfigurationFailed:
            return 7
        case .missingRedirectURL:
            return 8
        case .missingReturnURL:
            return 9
        case .webSessionError:
            return 10
        }
    }

    /// A localized description of the error.
    public var errorDescription: String {
        switch self {
        case .unknown:
            return ""
        case .disabled:
            return "Enable PayPal for this merchant in the Braintree Control Panel to use Local Payments."
        case .appSwitchFailed:
            return "Payment cannot be processed: the redirectUrl or paymentToken is nil.  Contact Braintree support if the error persists."
        case .integration:
            return "Failed to begin payment flow: BTLocalPaymentRequest localPaymentFlowDelegate can not be nil."
        case .noAccountData:
            return "Missing response data from /v1/payment_methods/ call."
        case .canceled(let localPaymentName):
            return "\(localPaymentName) flow was canceled by the user."
        case .failedToCreateNonce:
            return "Received valid response data, but missing `nonce` key value."
        case .fetchConfigurationFailed:
            return "Failed to fetch Braintree configuration."
        case .missingRedirectURL:
            return "Failed to complete payment flow due to missing redirectURL."
        case .missingReturnURL:
            return "An error occurred completing the payment authorization flow. The ASWebAuthenticationSession returned a nil URL."
        case .webSessionError(let error):
            return "ASWebAuthenticationSession failed with \(error.localizedDescription)"
        }
    }

    // MARK: - Equatable Conformance

    /// Returns `true` if both errors have the same error code. Associated values are not compared.
    public static func == (lhs: BTLocalPaymentError, rhs: BTLocalPaymentError) -> Bool {
        lhs.errorCode == rhs.errorCode
    }
}
