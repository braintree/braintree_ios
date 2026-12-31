import Foundation

/// Error details associated with SEPA Direct Debit.
public enum BTSEPADirectDebitError: Int, Error, CustomNSError, LocalizedError, Equatable {

    /// An unknown error occurred.
    ///
    /// Error code `0`.
    case unknown

    /// The customer canceled the SEPA Direct Debit flow.
    ///
    /// Error code `1`.
    case webFlowCanceled

    /// The URL returned from the web flow was invalid.
    ///
    /// Error code `2`.
    case resultURLInvalid

    /// The result of the create mandate request was nil and no error was returned.
    ///
    /// Error code `3`.
    case resultReturnedNil

    /// The approval URL is invalid.
    ///
    /// Error code `4`.
    case approvalURLInvalid

    /// The web authentication session result was nil and no error was returned.
    ///
    /// Error code `5`.
    case authenticationResultNil
    
    /// A body was not returned from the API during the request.
    ///
    /// Error code `6`.
    case noBodyReturned

    /// Unable to create a ``BTSEPADirectDebitNonce``.
    ///
    /// Error code `7`.
    case failedToCreateNonce

    /// The ``BTSEPADirectDebitClient`` was deallocated.
    ///
    /// Error code `8`.
    case deallocated

    /// The error domain for ``BTSEPADirectDebitError``.
    public static var errorDomain: String {
        "com.braintreepayments.SEPADirectDebitErrorDomain"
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
            
        case .webFlowCanceled:
            return "SEPA Direct Debit flow was canceled by the user."

        case .resultURLInvalid:
            return "The URL returned from the web flow result was invalid."

        case .resultReturnedNil:
            return "The result of the create mandate request was nil and no error was returned."
            
        case .approvalURLInvalid:
            return "The approval URL is invalid."
            
        case .authenticationResultNil:
            return "The web authentication session result was nil and no error was returned."
            
        case .noBodyReturned:
            return "A body was not returned from the API during the request."

        case .failedToCreateNonce:
            return "Unable to create BTSEPADirectDebitNonce. Nonce was not returned from the tokenize method."

        case .deallocated:
            return "BTSEPADirectDebitClient has been deallocated."
        }
    }
}
