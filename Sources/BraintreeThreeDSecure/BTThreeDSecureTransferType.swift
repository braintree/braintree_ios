/// The transfer type for an account funding transaction (AFT) associated with a 3D Secure lookup
@objc public enum BTThreeDSecureTransferType: Int {

    /// Unspecified
    case unspecified

    /// Account to account
    case accountToAccount

    /// Agent cash out
    case agentCashOut

    /// Boleto ticket
    case boletoTicket

    /// Business to business
    case businessToBusiness

    /// Credit card bill payment
    case creditCardBillPayment

    /// Fund disbursement
    case fundDisbursement

    /// Fund transfer
    case fundTransfer

    /// Merchant disbursement
    case merchantDisbursement

    /// Own debit prepaid transfer
    case ownDebitPrepaidTransfer

    /// Payroll disbursement
    case payrollDisbursement

    /// Person to person
    case personToPerson

    /// Person to person, bank initiated
    case personToPersonBankInitiated

    /// Person to person, card account
    case personToPersonCardAccount

    /// Prepaid top up
    case prepaidTopUp

    /// Wallet transfer
    case walletTransfer

    var stringValue: String? {
        switch self {
        case .unspecified: return nil
        case .accountToAccount: return "account_to_account"
        case .agentCashOut: return "agent_cash_out"
        case .boletoTicket: return "boleto_ticket"
        case .businessToBusiness: return "business_to_business"
        case .creditCardBillPayment: return "credit_card_bill_payment"
        case .fundDisbursement: return "fund_disbursement"
        case .fundTransfer: return "fund_transfer"
        case .merchantDisbursement: return "merchant_disbursement"
        case .ownDebitPrepaidTransfer: return "own_debit_prepaid_transfer"
        case .payrollDisbursement: return "payroll_disbursement"
        case .personToPerson: return "person_to_person"
        case .personToPersonBankInitiated: return "person_to_person_bank_initiated"
        case .personToPersonCardAccount: return "person_to_person_card_account"
        case .prepaidTopUp: return "prepaid_top_up"
        case .walletTransfer: return "wallet_transfer"
        }
    }
}
