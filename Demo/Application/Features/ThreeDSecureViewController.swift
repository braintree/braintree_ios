import UIKit
import BraintreeCard
import BraintreeThreeDSecure

class ThreeDSecureViewController: PaymentButtonBaseViewController {

    private let cardFormView = BTCardFormView()
    private let autofillButton = UIButton(type: .system)

    var callbackCountLabel = UILabel()
    var callbackCount: Int = 0
    
    lazy var threeDSecureClient = BTThreeDSecureClient(authorization: authorization)

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "3D Secure - Payment Flow"

        createSubviews()
        layoutConstraints()
    }

    override func createPaymentButton() -> UIView {
        let verifyNewCardButton = createButton(title: "Tokenize and Verify New Card", action: #selector(tappedToVerifyNewCard))

        callbackCountLabel.translatesAutoresizingMaskIntoConstraints = false
        callbackCountLabel.textAlignment = .center
        callbackCountLabel.font = .systemFont(ofSize: UIFont.smallSystemFontSize)

        callbackCount = 0
        updateCallbackCount()

        let stackView = UIStackView(arrangedSubviews: [verifyNewCardButton, callbackCountLabel])
        stackView.axis = .vertical
        stackView.alignment = .center
        stackView.distribution = .fillEqually
        stackView.translatesAutoresizingMaskIntoConstraints = false

        return stackView
    }

    @objc func tappedToVerifyNewCard() {
        callbackCount = 0
        updateCallbackCount()

        guard let card = CardHelpers.newCard(from: cardFormView) else {
            progressBlock("Fill in all the card fields.")
            return
        }
        let cardClient = BTCardClient(authorization: authorization)

        cardClient.tokenize(card) { tokenizedCard, error in
            guard let tokenizedCard else {
                self.progressBlock(error?.localizedDescription)
                return
            }

            self.progressBlock("Tokenized card, now verifying with 3DS")
            let threeDSecureRequest = self.createThreeDSecureRequest(with: tokenizedCard.nonce)

            self.threeDSecureClient.start(threeDSecureRequest) { threeDSecureResult, error in
                self.callbackCount += 1
                self.updateCallbackCount()
                self.logFinalResult(threeDSecureResult, error: error)

                guard let threeDSecureResult else {
                    if error as? BTThreeDSecureError == .canceled {
                        self.progressBlock("Canceled 🎲")
                    } else {
                        self.progressBlock(error?.localizedDescription)
                    }
                    return
                }

                self.completionBlock(threeDSecureResult.tokenizedCard)

                let threeDSecureInfo = threeDSecureResult.tokenizedCard?.threeDSecureInfo
                if threeDSecureInfo?.liabilityShiftPossible == true && threeDSecureInfo?.liabilityShifted == true {
                    self.progressBlock("Liability shift possible and liability shifted")
                    return
                } else {
                    self.progressBlock("3D Secure authentication was attempted but liability shift is not possible")
                    return
                }
            }
        }
    }

    private func logFinalResult(_ result: BTThreeDSecureResult?, error: Error?) {
        let info = result?.tokenizedCard?.threeDSecureInfo
        let nsError = error as NSError?
        print("""
        ===== 3DS FINAL RESULT (copy from here) =====
        result: \(result == nil ? "nil" : "non-nil")
        error: \(error.map { String(describing: $0) } ?? "nil")
        error.domain: \(nsError?.domain ?? "nil")
        error.code: \(nsError.map { String($0.code) } ?? "nil")
        error.localizedDescription: \(error?.localizedDescription ?? "nil")
        result.errorMessage: \(result?.errorMessage ?? "nil")
        info.status: \(info?.status ?? "nil")
        info.liabilityShifted: \(info?.liabilityShifted ?? false)
        info.liabilityShiftPossible: \(info?.liabilityShiftPossible ?? false)
        info.wasVerified: \(info?.wasVerified ?? false)
        info.threeDSecureVersion: \(info?.threeDSecureVersion ?? "nil")
        info.enrolled: \(info?.enrolled ?? "nil")
        info.lookupTransactionStatus: \(info?.lookupTransactionStatus ?? "nil")
        info.lookupTransactionStatusReason: \(info?.lookupTransactionStatusReason ?? "nil")
        info.authenticationTransactionStatus: \(info?.authenticationTransactionStatus ?? "nil")
        info.authenticationTransactionStatusReason: \(info?.authenticationTransactionStatusReason ?? "nil")
        info.eciFlag: \(info?.eciFlag ?? "nil")
        info.acsTransactionID: \(info?.acsTransactionID ?? "nil")
        info.dsTransactionID: \(info?.dsTransactionID ?? "nil")
        ===== END 3DS FINAL RESULT =====
        """)
    }

    @objc func tappedToAutofill3DSCard() {
        cardFormView.cardNumberTextField.text = "4000000000001091"
        cardFormView.expirationTextField.text = CardHelpers.generateFuture(.date)
        cardFormView.cvvTextField.text = "123"
        cardFormView.postalCodeTextField.text = "12345"
    }

    private func createThreeDSecureRequest(with nonce: String) -> BTThreeDSecureRequest {
        
        let billingAddress = BTThreeDSecurePostalAddress(
            givenName: "Jill",
            surname: "Doe",
            streetAddress: "555 Smith St.",
            extendedAddress: "#5",
            locality: "Oakland",
            region: "CA",
            postalCode: "12345",
            countryCodeAlpha2: "US",
            phoneNumber: "8101234567"
        )

        let request = BTThreeDSecureRequest(
            amount: "10.32",
            nonce: nonce,
            accountType: .credit,
            billingAddress: billingAddress,
            email: "test@example.com",
            renderTypes: [.otp, .singleSelect, .multiSelect, .oob, .html],
            requestedExemptionType: .unspecified,
            shippingMethod: .sameDay,
            uiType: .both,
            v2UICustomization: createUICustomization(),
            requestorAppURL: "com.braintreepayments.Demo.payments://x-callback-url/braintree/threedsecure"
        )
        
        request.threeDSecureRequestDelegate = self
        
        return request
    }

    private func createUICustomization() -> BTThreeDSecureV2UICustomization {
        let toolbarCustomization = BTThreeDSecureV2ToolbarCustomization()
        toolbarCustomization.headerText = "Braintree 3DS Checkout"
        toolbarCustomization.backgroundColor = "#FF5A5F"
        toolbarCustomization.buttonText = "Close"
        toolbarCustomization.textColor = "#222222"
        toolbarCustomization.textFontSize = 18
        toolbarCustomization.textFontName = "AmericanTypewriter"

        let buttonCustomization = BTThreeDSecureV2ButtonCustomization()
        buttonCustomization.backgroundColor = "#FFC0CB"
        buttonCustomization.cornerRadius = 20

        let textBoxCustomization = BTThreeDSecureV2TextBoxCustomization()
        textBoxCustomization.borderColor = "#ADD8E6"
        textBoxCustomization.cornerRadius = 10
        textBoxCustomization.borderWidth = 5

        let labelCustomization = BTThreeDSecureV2LabelCustomization()
        labelCustomization.headingTextColor = "#A020F0"
        labelCustomization.headingTextFontSize = 24
        labelCustomization.headingTextFontName = "AmericanTypewriter"

        let uiCustomization = BTThreeDSecureV2UICustomization()
        uiCustomization.toolbarCustomization = toolbarCustomization
        uiCustomization.textBoxCustomization = textBoxCustomization
        uiCustomization.labelCustomization = labelCustomization
        uiCustomization.setButton(buttonCustomization, buttonType: .verify)

        return uiCustomization
    }

    private func updateCallbackCount() {
        callbackCountLabel.text = "Callback Count: \(callbackCount)"
    }

    private func createSubviews() {
        cardFormView.translatesAutoresizingMaskIntoConstraints = false
        cardFormView.hidePhoneNumberField = true

        autofillButton.setTitle("Autofill 3DS Card", for: .normal)
        autofillButton.setTitleColor(.blue, for: .normal)
        autofillButton.addTarget(self, action: #selector(tappedToAutofill3DSCard), for: .touchUpInside)
        autofillButton.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(cardFormView)
        view.addSubview(autofillButton)
    }

    private func layoutConstraints() {
        NSLayoutConstraint.activate([
            cardFormView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            cardFormView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            cardFormView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            cardFormView.heightAnchor.constraint(equalToConstant: 200),

            autofillButton.topAnchor.constraint(equalTo: cardFormView.bottomAnchor, constant: 10),
            autofillButton.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 10),
            autofillButton.heightAnchor.constraint(equalToConstant: 30)
        ])
    }
}

// MARK: - BTThreeDSecureRequestDelegate Conformance

extension ThreeDSecureViewController: BTThreeDSecureRequestDelegate {

    func onLookupComplete(
        _ request: BTThreeDSecureRequest,
        lookupResult: BTThreeDSecureResult,
        next: @escaping () -> Void
    ) {
        let lookup = lookupResult.lookup
        let info = lookupResult.tokenizedCard?.threeDSecureInfo
        print("""
        ===== 3DS LOOKUP (copy from here) =====
        errorMessage: \(lookupResult.errorMessage ?? "nil")
        lookup.threeDSecureVersion: \(lookup?.threeDSecureVersion ?? "nil")
        lookup.isThreeDSecureVersion2: \(lookup?.isThreeDSecureVersion2 ?? false)
        lookup.requiresUserAuthentication: \(lookup?.requiresUserAuthentication ?? false)
        lookup.transactionID: \(lookup?.transactionID ?? "nil")
        lookup.acsURL: \(lookup?.acsURL?.absoluteString ?? "nil")
        info.enrolled: \(info?.enrolled ?? "nil")
        info.status: \(info?.status ?? "nil")
        info.liabilityShifted: \(info?.liabilityShifted ?? false)
        info.liabilityShiftPossible: \(info?.liabilityShiftPossible ?? false)
        info.lookupTransactionStatus: \(info?.lookupTransactionStatus ?? "nil")
        info.lookupTransactionStatusReason: \(info?.lookupTransactionStatusReason ?? "nil")
        info.authenticationTransactionStatus: \(info?.authenticationTransactionStatus ?? "nil")
        info.authenticationTransactionStatusReason: \(info?.authenticationTransactionStatusReason ?? "nil")
        info.eciFlag: \(info?.eciFlag ?? "nil")
        ===== END 3DS LOOKUP =====
        """)
        next()
    }
}
