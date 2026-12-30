import Foundation
import PayPalMessages

/// Receives events from a ``BTPayPalMessagingView``.
/// - Warning: This module is in beta. Its public API may change or be removed in future releases.
public protocol BTPayPalMessagingDelegate: AnyObject {

    /// Called when the customer taps the message.
    func didSelect(_ payPalMessagingView: BTPayPalMessagingView)

    /// Called when the customer begins the PayPal Credit application.
    func willApply(_ payPalMessagingView: BTPayPalMessagingView)

    /// Called when the message starts to fetch its data, before it appears.
    func willAppear(_ payPalMessagingView: BTPayPalMessagingView)

    /// Called when the message has rendered.
    func didAppear(_ payPalMessagingView: BTPayPalMessagingView)

    /// Called when the message encounters an error, such as a failure to fetch the Braintree configuration. See ``BTPayPalMessagingError``.
    func onError(_ payPalMessagingView: BTPayPalMessagingView, error: Error)
}
