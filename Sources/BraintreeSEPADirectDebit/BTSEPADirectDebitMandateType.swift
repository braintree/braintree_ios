import Foundation

/// Mandate type for the SEPA Direct Debit request.
@objc public enum BTSEPADirectDebitMandateType: Int {

    /// A mandate for a single payment.
    case oneOff

    /// A mandate for recurring payments.
    case recurrent

    var description: String {
        switch self {
        case .oneOff:
            return "ONE_OFF"

        case .recurrent:
            return "RECURRENT"
        }
    }

    static func getMandateType(from stringValue: String?) -> BTSEPADirectDebitMandateType? {
        switch stringValue {
        case BTSEPADirectDebitMandateType.oneOff.description:
            return .oneOff

        case BTSEPADirectDebitMandateType.recurrent.description:
            return .recurrent

        default:
            return nil
        }
    }
}
