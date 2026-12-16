import Foundation

#if canImport(BraintreeCore)
import BraintreeCore
#endif

extension BTPaymentActionsClient {

    // MARK: - Internal Methods

    /// Drives the Payment Action forward until a terminal outcome or a handoff boundary, running any
    /// recognized 3D Secure step along the way. Shared by `submitForPaymentAction` and `handleNextAction`;
    /// the caller owns the in-flight guard.
    /// - Parameter startingPaymentAction: the Payment Action to start from, e.g. the response to
    ///   `setPaymentActionPaymentMethod`. When `nil`, the current one is fetched first.
    @MainActor
    func drive(startingWith startingPaymentAction: BTPaymentAction?) async throws -> BTPaymentActionResult {
        // Shared across every step in this call so device data collection and the challenge use the same
        // CardinalSession, as the existing 3DS flow does. Built lazily so non-3DS merchants never construct it.
        var threeDSecureProvider: BTPaymentActionThreeDSecureProvider?

        // Tracks whether this call ever actually drove a 3DS action, so the `payment-actions:verify:*`
        // lifecycle events only fire for calls that engaged 3DS — many calls never
        // touch 3DS at all (e.g. a Payment Action that's already `.readyForConfirmation`).
        var didEngageThreeDSecure = false

        // Not `[weak self]`: `handler` is local and never outlives this call, so there's no retain cycle,
        // and `self` stays alive for the whole method.
        let handler = NextActionHandler(
            fetchPaymentAction: {
                try await self.getPaymentAction()
            },
            resolveCustomerAction: { nextAction in
                let provider: BTPaymentActionThreeDSecureProvider
                if let existingThreeDSecureProvider = threeDSecureProvider {
                    provider = existingThreeDSecureProvider
                } else {
                    self.apiClient.sendAnalyticsEvent(BTPaymentActionAnalytics.verifyStarted)
                    didEngageThreeDSecure = true
                    provider = try await self.makeThreeDSecureProvider()
                    threeDSecureProvider = provider
                }

                return try await self.resolveCustomerAction(nextAction, using: provider)
            }
        )

        do {
            let driveResult = try await handler.drive(startingWith: startingPaymentAction)

            switch driveResult {
            case .paymentAction(let paymentAction):
                if didEngageThreeDSecure {
                    notifyThreeDSecureSuccess()
                }
                return result(from: paymentAction)
            case .threeDSecureStepRepeated(let paymentAction):
                // The merchant still gets `.customerActionRequired`, but 3DS didn't complete.
                notifyThreeDSecureFailure(description: NextActionHandler.stepRepeatedDescription)
                return result(from: paymentAction)
            case .threeDSecureCanceled(let id):
                // The canceled/failed lifecycle event for an abandoned challenge already fired in
                // `resolveCustomerAction`, at the point the abandonment reason (cancel vs. timeout)
                // was actually known.
                return BTPaymentActionResult(type: .threeDSecureCanceled, id: id)
            }
        } catch {
            if didEngageThreeDSecure {
                notifyThreeDSecureFailure(description: error.localizedDescription)
            }
            throw error
        }
    }

    // MARK: - Analytics Helper Methods

    private func notifyThreeDSecureSuccess() {
        apiClient.sendAnalyticsEvent(BTPaymentActionAnalytics.verifySucceeded)
    }

    private func notifyThreeDSecureFailure(description: String) {
        apiClient.sendAnalyticsEvent(BTPaymentActionAnalytics.verifyFailed, errorDescription: description)
    }
}
