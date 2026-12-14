import Foundation

enum BTPayPalAnalytics {
    
    // MARK: - Tokenize Events
    
    // Counted in conversion rates

    static let tokenizeStarted = "paypal:tokenize:started"
    static let tokenizeFailed = "paypal:tokenize:failed"
    static let tokenizeSucceeded = "paypal:tokenize:succeeded"
    static let tokenizeDuplicateRequest = "paypal:tokenize:duplicate-request"
   
    // MARK: - Browser Presentation Events
  
    static let browserPresentationStarted = "paypal:tokenize:browser-presentation:started"
    static let browserPresentationSucceeded = "paypal:tokenize:browser-presentation:succeeded"
    static let browserPresentationFailed = "paypal:tokenize:browser-presentation:failed"
    
    // MARK: - Browser Login Events
    
    // general cancel used in conversion rates
    static let browserLoginCanceled = "paypal:tokenize:browser-login:canceled"
    // specific cancel from permission alert
    static let browserLoginAlertCanceled = "paypal:tokenize:browser-login:alert-canceled"

    // MARK: - Additional Conversion events

    static let handleReturnStarted = "paypal:tokenize:handle-return:started"

    // MARK: - App Switch events

    static let appSwitchStarted = "paypal:tokenize:app-switch:started"
    static let appSwitchSucceeded = "paypal:tokenize:app-switch:succeeded"
    static let appSwitchFailed = "paypal:tokenize:app-switch:failed"
    /// Sent when the merchant app becomes active again during an App Switch, with or without a return URL
    static let appSwitchHostDidBecomeActive = "paypal:tokenize:app-switch:host-did-become-active"

    // MARK: - Web authentication session fallback events

    /// Sent when the App Switch universal link did not open the PayPal app and the flow falls back to `ASWebAuthenticationSession`
    static let webAuthenticationSessionStarted = "paypal:tokenize:web-authentication-session-switch:started"
    static let webAuthenticationSessionSucceeded = "paypal:tokenize:web-authentication-session-switch:succeeded"
    static let webAuthenticationSessionFailed = "paypal:tokenize:web-authentication-session-switch:failed"
}
