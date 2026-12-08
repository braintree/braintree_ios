import Foundation
import BraintreePaymentActions

/// Runs one payment from card submission to a final outcome, playing the merchant for MANUAL
/// confirmation. After a confirm, the reported state is the result (as in a card-only flow), unless 3D Secure
/// is still pending, in which case it re-enters via `handleNextAction` instead of assuming the payment completed.
@MainActor
struct PaymentFlowDriver {

    static let maxSteps = 5

    let service: PaymentActionsFlowService
    let confirmation: PaymentActionMode
    let onProgress: (String) -> Void

    func run(card: BTCreditCard) async throws -> PaymentOutcome {
        onProgress("Submitting payment method...")
        var outcome = try await service.submit(card: card)
        var isSubmitResult = true

        for _ in 0..<Self.maxSteps {
            switch outcome.status {
            case .confirmationRequired where confirmation == .manual:
                onProgress("Merchant confirming Payment Action...")
                let confirmed = try await service.confirm(paymentActionID: outcome.paymentActionID)
                if confirmed.status != .customerActionRequired {
                    return confirmed
                }
                onProgress("Continuing from the Payment Action's state...")
                outcome = try await service.handleNextAction()
                isSubmitResult = false

            case .customerActionRequired, .processing:
                // A result from `handleNextAction` is final here: the SDK already drove what it can,
                // so calling it again would loop without making progress.
                guard isSubmitResult else { return outcome }
                onProgress("Driving the next action...")
                outcome = try await service.handleNextAction()
                isSubmitResult = false

            default:
                return outcome
            }
        }
        return outcome
    }
}
