import Foundation

/// Details about the shopper and the purchase, used to create or update a customer session and to generate recommendations.
/// - Warning: This feature is in beta. Its public API may change or be removed in future releases.
public struct BTCustomerSessionRequest {

    let hashedEmail: String?
    let hashedPhoneNumber: String?
    let payPalAppInstalled: Bool?
    let venmoAppInstalled: Bool?
    let purchaseUnits: [BTPurchaseUnit]?
    let payPalCampaigns: [ShopperInsightsCampaign]?

    /// Creates a BTCustomerSessionRequest
    /// - Parameters:
    ///   - hashedEmail: Optional: The customer's email address hashed via SHA256 algorithm.
    ///   - hashedPhoneNumber: Optional: The customer's phone number hashed via SHA256 algorithm.
    ///   - payPalAppInstalled: Optional: Whether the PayPal app is installed on the device.
    ///   - venmoAppInstalled: Optional: Whether the Venmo app is installed on the device.
    ///   - purchaseUnits: Optional: The list of purchase units containing the amount and currency code.
    ///   - payPalCampaigns: Optional: PayPal campaigns displayed to the customer in the shopping journey.
    /// - Warning: This feature is in beta. Its public API may change or be removed in future releases.
    public init(
        hashedEmail: String? = nil,
        hashedPhoneNumber: String? = nil,
        payPalAppInstalled: Bool? = nil,
        venmoAppInstalled: Bool? = nil,
        purchaseUnits: [BTPurchaseUnit]? = nil,
        payPalCampaigns: [ShopperInsightsCampaign]? = nil
    ) {
        self.hashedEmail = hashedEmail
        self.hashedPhoneNumber = hashedPhoneNumber
        self.payPalAppInstalled = payPalAppInstalled
        self.venmoAppInstalled = venmoAppInstalled
        self.purchaseUnits = purchaseUnits
        self.payPalCampaigns = payPalCampaigns
    }
}
