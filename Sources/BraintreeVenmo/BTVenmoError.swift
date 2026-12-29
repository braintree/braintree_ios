import Foundation

/// Errors returned by the Venmo app when it switches back to your app.
public enum BTVenmoAppSwitchError: Error, CustomNSError, LocalizedError, Equatable {

    /// The Venmo return URL contained an error.
    ///
    /// The error code and message come from the return URL.
    case returnURLError(Int, String?)

    /// The error domain for ``BTVenmoAppSwitchError``.
    public static var errorDomain: String {
        "com.braintreepayments.BTVenmoAppSwitchReturnURLErrorDomain"
    }

    /// The error code returned in the Venmo return URL.
    public var errorCode: Int {
        switch self {
        case .returnURLError(let errorCode, _):
            return errorCode
        }
    }

    /// The error message returned in the Venmo return URL, if any.
    public var errorDescription: String? {
        switch self {
        case .returnURLError(_, let errorMessage):
            return errorMessage
        }
    }
}

/// Errors associated with Venmo.
public enum BTVenmoError: Error, CustomNSError, LocalizedError, Equatable {

    /// An unknown error occurred.
    ///
    /// Error code `0`.
    case unknown

    /// Venmo is not enabled for the merchant account.
    ///
    /// Error code `1`.
    case disabled

    /// The bundle display name (`CFBundleDisplayName`) is missing from your Info.plist.
    ///
    /// Error code `2`.
    case bundleDisplayNameMissing

    /// The app switch to Venmo could not complete.
    ///
    /// Error code `3`.
    case appSwitchFailed

    /// The Venmo return URL is invalid.
    ///
    /// Error code `4`.
    case invalidReturnURL(String)

    /// No body was returned from the request.
    ///
    /// Error code `5`.
    case invalidBodyReturned

    /// The redirect URL for the request is invalid.
    ///
    /// Error code `6`.
    case invalidRedirectURL(String)

    /// The Braintree configuration could not be fetched.
    ///
    /// Error code `7`.
    case fetchConfigurationFailed

    /// Enriched customer data collection is disabled for the merchant account.
    ///
    /// Error code `8`.
    case enrichedCustomerDataDisabled
    
    /// The user canceled the Venmo flow.
    ///
    /// Error code `9`.
    case canceled

    /// One or more values in the redirect URL are invalid.
    ///
    /// Error code `10`.
    case invalidRedirectURLParameter

    /// The error domain for ``BTVenmoError``.
    public static var errorDomain: String {
        "com.braintreepayments.BTVenmoErrorDomain"
    }

    /// The numeric error code for this error.
    public var errorCode: Int {
        switch self {
        case .unknown:
            return 0
        case .disabled:
            return 1
        case .bundleDisplayNameMissing:
            return 2
        case .appSwitchFailed:
            return 3
        case .invalidReturnURL:
            return 4
        case .invalidBodyReturned:
            return 5
        case .invalidRedirectURL:
            return 6
        case .fetchConfigurationFailed:
            return 7
        case .enrichedCustomerDataDisabled:
            return 8
        case .canceled:
            return 9
        case .invalidRedirectURLParameter:
            return 10
        }
    }

    /// A localized description of the error.
    public var errorDescription: String? {
        switch self {
        case .unknown:
            return "An unknown error occurred. Please contact support."
        case .disabled:
            return "Venmo is not enabled for this merchant account."
        case .bundleDisplayNameMissing:
            return "CFBundleDisplayName must be non-nil. Please set 'Bundle display name' in your Info.plist."
        case .appSwitchFailed:
            return "UIApplication failed to perform app switch to Venmo."
        case .invalidReturnURL(let missingValue):
            return "Return URL is missing \(missingValue)"
        case .invalidBodyReturned:
            return "The request returned a body that was missing or nil."
        case .invalidRedirectURL(let description):
            return description
        case .fetchConfigurationFailed:
            return "Failed to fetch Braintree configuration."
        case .enrichedCustomerDataDisabled:
            return "Cannot collect customer data when ECD is disabled. Enable this feature in the Control Panel to collect this data."
        case .canceled:
            return "Venmo flow was canceled by the user."
        case .invalidRedirectURLParameter:
            return "One or more values in redirect URL are invalid."
        }
    }
}
