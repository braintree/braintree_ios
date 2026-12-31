import Foundation

/// A single payment recommendation.
/// - Warning: This feature is in beta. Its public API may change or be removed in future releases.
public struct BTPaymentOptions {

    /// The recommended payment option, such as PayPal or Venmo.
    public let paymentOption: String

    /// The priority of this option relative to the other recommendations.
    public let recommendedPriority: Int
}
