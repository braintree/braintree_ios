import Foundation

///  Error details associated with Payment Actions.
///
/// Network and HTTP errors from the underlying request are not wrapped; they're thrown as the standard
/// Braintree HTTP errors.
public enum BTPaymentActionError: Error, CustomNSError, LocalizedError, Equatable {

    /// 0. The Payment Action response couldn't be used, for example it was missing its id or status, or a
    /// next action was missing required fields. The associated value says what was wrong.
    case invalidResponse(String)

    /// 1. `BTPaymentActionsClient` was created with a tokenization key. Payment Actions requires a client
    /// token, matching the existing 3D Secure module's same requirement.
    case clientTokenRequired

    /// 2. `submitForPaymentAction` or `handleNextAction` was called while a previous call on this client
    /// was still in flight. Wait for the first call to finish.
    case alreadyInProgress

    /// 3. The merchant account isn't set up for 3D Secure, so the SDK can't run a 3D Secure step. Enable
    /// 3D Secure on the merchant account.
    case threeDSecureNotConfigured

    /// 4. A 3D Secure challenge was about to be shown while the app was not in the foreground. Call again
    /// when the app is active.
    case foregroundRequired

    /// 5. A 3D Secure challenge did not finish within the SDK's time limit.
    case threeDSecureTimedOut

    /// 6. A 3D Secure step failed for a reason the merchant can't act on. The associated value says what
    /// went wrong, for support.
    case threeDSecureFailed(String)

    /// 7. A Payment Action's version went backwards between two fetches, which should never happen and
    /// indicates a stale or out-of-order response. Not thrown yet: `version` is an opaque string, so the SDK
    /// can't tell whether it went backwards.
    ///
    /// TODO: Throw this again from a `clientVersion` check once the backend confirms the type and ordering
    /// guarantee of `clientVersion`, or remove the case.
    case versionAnomaly

    public static var errorDomain: String {
        "com.braintreepayments.BTPaymentActionErrorDomain"
    }

    public var errorCode: Int {
        switch self {
        case .invalidResponse:
            return 0
        case .clientTokenRequired:
            return 1
        case .alreadyInProgress:
            return 2
        case .threeDSecureNotConfigured:
            return 3
        case .foregroundRequired:
            return 4
        case .threeDSecureTimedOut:
            return 5
        case .threeDSecureFailed:
            return 6
        case .versionAnomaly:
            return 7
        }
    }

    public var errorDescription: String? {
        switch self {
        case .invalidResponse(let reason):
            return "The Payment Action response was invalid: \(reason)"
        case .clientTokenRequired:
            return "A client token must be used for Payment Actions integrations."
        case .alreadyInProgress:
            return "A Payment Actions call was made while a previous one on this client was still in flight."
        case .threeDSecureNotConfigured:
            return "3D Secure isn't set up for this merchant account."
        case .foregroundRequired:
            return "A 3D Secure challenge requires the app to be in the foreground."
        case .threeDSecureTimedOut:
            return "The 3D Secure challenge did not finish within the expected time."
        case .threeDSecureFailed(let reason):
            return "3D Secure failed: \(reason)"
        case .versionAnomaly:
            return "Payment Action version decreased between fetches."
        }
    }

    // MARK: - Equatable Conformance

    /// Errors are equal when they are the same kind; the associated reason is only for diagnostics.
    public static func == (lhs: BTPaymentActionError, rhs: BTPaymentActionError) -> Bool {
        lhs.errorCode == rhs.errorCode
    }
}
