import Foundation

/// A `BTCustomerSessionRequest`for creating a customer session.
/// - Warning: This feature is in beta. It's public API may change or be removed in future releases.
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
    ///   - hashedPhoneNumber: Optional: The customer's phone number hased via SHA256 algorithm.
    ///   - venmoAppInstalled: Optional: Checks whether the Venmo app is installed on the device.
    ///   - purchaseUnits: Optional: The list of purchase units containing the amount and currency code.
    ///   - payPalCampaigns: Optional: PayPal campaigns displayed to the customer in the shopping journey.
    /// - Warning: This feature is in beta. It's public API may change or be removed in future releases.
    public init(
        hashedEmail: String? = nil,
        hashedPhoneNumber: String? = nil,
        venmoAppInstalled: Bool? = nil,
        purchaseUnits: [BTPurchaseUnit]? = nil,
        payPalCampaigns: [ShopperInsightsCampaign]? = nil
    ) {
        self.hashedEmail = hashedEmail
        self.hashedPhoneNumber = hashedPhoneNumber
        self.payPalAppInstalled = nil
        self.venmoAppInstalled = venmoAppInstalled
        self.purchaseUnits = purchaseUnits
        self.payPalCampaigns = payPalCampaigns
    }

    /// Creates a BTCustomerSessionRequest
    /// - Parameters:
    ///   - hashedEmail: Optional: The customer's email address hashed via SHA256 algorithm.
    ///   - hashedPhoneNumber: Optional: The customer's phone number hased via SHA256 algorithm.
    ///   - payPalAppInstalled: Whether the PayPal app is installed on the device. This value is no longer needed.
    ///   - venmoAppInstalled: Optional: Checks whether the Venmo app is installed on the device.
    ///   - purchaseUnits: Optional: The list of purchase units containing the amount and currency code.
    ///   - payPalCampaigns: Optional: PayPal campaigns displayed to the customer in the shopping journey.
    /// - Warning: Deprecated. Use `init(hashedEmail:hashedPhoneNumber:venmoAppInstalled:purchaseUnits:payPalCampaigns:)` instead.
    ///   This initializer will be removed in the next major version.
    @available(
        *,
        deprecated,
        message: "payPalAppInstalled is no longer needed. Please use the initializer without payPalAppInstalled. This initializer will be removed in the next major version."
    )
    public init(
        hashedEmail: String? = nil,
        hashedPhoneNumber: String? = nil,
        payPalAppInstalled: Bool?,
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
