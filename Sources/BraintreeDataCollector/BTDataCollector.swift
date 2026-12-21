import Foundation
import CoreLocation
import PPRiskMagnes
import Security
import BraintreeCore

/// Braintree's advanced fraud protection solution.
///
/// Use `BTDataCollector` to collect device data and send it to your server with your transaction requests.
@objc public class BTDataCollector: NSObject {
    
    var config: BTConfiguration?

    var apiClient: BTAPIClient

    ///  Initializes a `BTDataCollector` instance.
    /// - Parameter  authorization: A valid client token or tokenization key used to authorize API calls.
    @objc(initWithAuthorization:)
    public init(authorization: String) {
        self.apiClient = BTAPIClient(authorization: authorization)
    }
    
    // MARK: Public methods
    
    /// Returns a client metadata ID.
    /// - Parameter pairingID: A pairing ID to associate with this clientMetadataID must be 10-32 chars long or null
    /// - Returns: A client metadata ID to send as a header
    /// - Note: This returns a raw client metadata ID, which is not the correct format for device data when creating a transaction. Instead, it is recommended to use `collectDeviceData`.
    @objc public func clientMetadataID(_ pairingID: String?) -> String {
        generateClientMetadataID(pairingID, disableBeacon: false, configuration: nil, data: nil)
    }
    
    /// Collects device data based on your merchant configuration.
    ///
    ///  We recommend that you call this method as early as possible, e.g. at app launch. If that's too early,
    ///  calling it when the customer initiates checkout is also fine.
    ///  Use the return value on your server, e.g. with `Transaction.sale`.
    ///  - Parameter completion:  A completion block that returns either a device data string that should be passed into server-side calls, such as `Transaction.sale`, or an error with the failure reason.
    @objc public func collectDeviceData(_ completion: @escaping (String?, Error?) -> Void) {
        Task {
            do {
                let deviceData = try await collectDeviceData()
                await MainActor.run {
                    completion(deviceData, nil)
                }
            } catch {
                await MainActor.run {
                    completion(nil, error)
                }
            }
        }
    }

    /// Collects device data based on your merchant configuration.
    ///
    ///  We recommend that you call this method as early as possible, e.g. at app launch. If that's too early,
    ///  calling it when the customer initiates checkout is also fine.
    ///  Use the return value on your server, e.g. with `Transaction.sale`.
    /// - Returns: A device data string that should be passed into server-side calls, such as `Transaction.sale`.
    /// - Throws: An `Error` describing the failure
    public func collectDeviceData() async throws -> String {
        let configuration = try await fetchConfiguration()

        // MagnesSDK.shared().setUp accesses UIPasteboard internally, which requires the main thread.
        let clientMetadataID: String = await MainActor.run {
            generateClientMetadataID(with: configuration)
        }
        let dataDictionary: [String: String] = ["correlation_id": clientMetadataID]

        guard let jsonData = try? JSONSerialization.data(withJSONObject: dataDictionary) else {
            throw BTDataCollectorError.jsonSerializationFailure
        }

        guard let deviceData = String(data: jsonData, encoding: .utf8) else {
            throw BTDataCollectorError.encodingFailure
        }

        return deviceData
    }

    /// This method should be used for markets where high coverage of device data
    /// is needed (ex: Predictions Market). Collects device data based on
    /// your merchant configuration.
    ///
    /// We recommend that you call this method as early as possible, e.g. at app
    /// launch. If that's too early, calling it when the customer initiates checkout
    /// is also fine. When using this method you should only proceed if a success is
    /// returned. In cases where an error is returned, retrying this method is recommended.
    ///
    /// Use the return value on your server, e.g. with `Transaction.sale`, or in
    /// client side requests such as PayPal, Venmo, or Local Payment Methods.
    /// - Parameters:
    ///   - riskCorrelationID: Optional: A risk correlation ID to associate with this device data collection
    ///   - completion: A completion block that returns either a device data string or an error with the failure reason. Retries are recommended on failure.
    @objc public func collectDeviceDataOnSuccess(
        riskCorrelationID: String? = nil,
        _ completion: @escaping (String?, Error?) -> Void
    ) {
        Task {
            do {
                let configuration = try await fetchConfiguration()

                self.config = configuration
                let magnesEnvironment = self.getMagnesEnvironment(from: self.config)

                // MagnesSDK.shared().setUp accesses UIPasteboard internally, which requires the main thread.
                await MainActor.run {
                    try? MagnesSDK.shared().setUp(
                        setEnviroment: magnesEnvironment,
                        setOptionalAppGuid: self.deviceIdentifier(),
                        disableRemoteConfiguration: false,
                        disableBeacon: false,
                        magnesSource: .BRAINTREE
                    )
                }

                var magnesResult: MagnesResult?
                magnesResult = try? MagnesSDK.shared().collectAndSubmit(
                    withPayPalClientMetadataId: riskCorrelationID ?? "",
                    withAdditionalData: [:]
                ) { status, _ in
                    switch status {
                    case .success:
                        let clientMetadataID = magnesResult?.getPayPalClientMetaDataId() ?? ""
                        let data: [String: String] = ["correlation_id": clientMetadataID]

                        guard let jsonData = try? JSONSerialization.data(withJSONObject: data) else {
                            completion(nil, BTDataCollectorError.jsonSerializationFailure)
                            return
                        }

                        guard let deviceData = String(data: jsonData, encoding: .utf8) else {
                            completion(nil, BTDataCollectorError.encodingFailure)
                            return
                        }

                        completion(deviceData, nil)

                    case .error:
                        completion(nil, BTDataCollectorError.callbackSubmitError)
                    case .timeout:
                        completion(nil, BTDataCollectorError.callbackSubmitTimeout)
                    @unknown default:
                        completion(nil, BTDataCollectorError.unknown)
                    }
                }
            } catch {
                completion(nil, error)
            }
        }
    }

    /// This method should be used for markets where high coverage of device data
    /// is needed (ex: Predictions Market). Collects device data based on
    /// your merchant configuration.
    ///
    /// We recommend that you call this method as early as possible, e.g. at app
    /// launch. If that's too early, calling it when the customer initiates checkout
    /// is also fine. When using this method you should only proceed if a success is
    /// returned. In cases where an error is returned, retrying this method is recommended.
    ///
    /// Use the return value on your server, e.g. with `Transaction.sale`, or in
    /// client side requests such as PayPal, Venmo, or Local Payment Methods.
    /// - Parameter riskCorrelationID: Optional: A risk correlation ID to associate with this device data collection.
    /// - Returns: A device data string that should be passed into server-side calls, such as `Transaction.sale`.
    /// - Throws: An `Error` describing the failure or timeout. Retries are recommended on failure to ensure coverage.
    public func collectDeviceDataOnSuccess(riskCorrelationID: String? = nil) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            collectDeviceDataOnSuccess(riskCorrelationID: riskCorrelationID) { deviceData, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if let deviceData {
                    continuation.resume(returning: deviceData)
                }
            }
        }
    }

    // MARK: Internal methods

    func fetchConfiguration() async throws -> BTConfiguration {
        try await apiClient.fetchOrReturnRemoteConfiguration()
    }

    func getMagnesEnvironment(from configuration: BTConfiguration?) -> MagnesSDK.Environment {
        switch configuration?.environment {
        case "production":
            return .LIVE
        case "sandbox":
            return .SANDBOX
        default:
            return .LIVE
        }
    }
    
    func generateClientMetadataID(with configuration: BTConfiguration) -> String {
        generateClientMetadataID("", disableBeacon: false, configuration: configuration, data: nil)
    }
    
    func generateClientMetadataID(
        _ clientMetadataID: String?,
        disableBeacon: Bool,
        configuration: BTConfiguration?,
        data: [String: String]?
    ) -> String {
        if let configuration {
            config = configuration
        }

        let mangnesEnvironment = getMagnesEnvironment(from: config)

        try? MagnesSDK.shared().setUp(
            setEnviroment: mangnesEnvironment,
            setOptionalAppGuid: deviceIdentifier(),
            disableRemoteConfiguration: false,
            disableBeacon: disableBeacon,
            magnesSource: .BRAINTREE
        )

        let result = try? MagnesSDK.shared().collectAndSubmit(
            withPayPalClientMetadataId: clientMetadataID ?? "",
            withAdditionalData: data ?? [:]
        )

        return result?.getPayPalClientMetaDataId() ?? ""
    }
    
    private func deviceIdentifier() -> String {
        // See if we already have an identifier in the keychain
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "Service",
            kSecAttrAccount as String: "com.braintreepayments.Braintree-API.PayPal_MPL_DeviceGUID",
            kSecReturnData as String: true
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecSuccess,
            let data = item as? Data,
            let identifier = String(data: data, encoding: .utf8) {
            return identifier
        }

        // If not, generate a new one and save it
        let newIdentifier = UUID().uuidString
        query[kSecValueData as String] = newIdentifier.data(using: .utf8)
        query[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        SecItemAdd(query as CFDictionary, nil)
        return newIdentifier
    }
}
