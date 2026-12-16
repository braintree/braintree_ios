import XCTest
import CardinalMobile
@testable import BraintreeCore
@testable import BraintreeTestShared
@testable import BraintreePaymentActions

class BTPaymentActionsClient_Tests: XCTestCase {

    let authorization: String = TestClientTokenFactory.token(withVersion: 3)
    var mockAPIClient: MockAPIClient!
    var sut: BTPaymentActionsClient!

    override func setUp() {
        super.setUp()
        mockAPIClient = MockAPIClient(authorization: authorization)
        sut = BTPaymentActionsClient(authorization: authorization)
        sut.apiClient = mockAPIClient

        // Only consulted when handleNextAction actually drives a 3DS nextAction; stubbed here so
        // those specific tests don't need to repeat it.
        mockAPIClient.cannedConfigurationResponseBody = BTJSON(value: [
            "threeDSecure": ["cardinalAuthenticationJWT": "fake-cardinal-authentication-jwt"]
        ])
    }

    // MARK: - Initializer

    func testInit_authorizationOnly_defaultsThreeDSecureLaunchOptions() {
        let client = BTPaymentActionsClient(authorization: authorization)

        XCTAssertEqual(client.threeDSecureLaunchOptions.uiType, .both)
        XCTAssertNil(client.threeDSecureLaunchOptions.requestorAppURL)
    }

    func testInit_withThreeDSecureLaunchOptions_storesProvidedOptions() {
        let options = BTPaymentActionThreeDSecureOptions()
        options.uiType = .native

        let client = BTPaymentActionsClient(authorization: authorization, threeDSecureLaunchOptions: options)

        XCTAssertEqual(client.threeDSecureLaunchOptions.uiType, .native)
    }

    // MARK: - Client Token Requirement

    func testSubmitForPaymentAction_tokenizationKey_throwsClientTokenRequired() async {
        mockAPIClient = MockAPIClient(authorization: "development_tokenization_key")
        sut.apiClient = mockAPIClient

        do {
            _ = try await sut.submitForPaymentAction(MockPaymentActionRequest())
            XCTFail("Expected clientTokenRequired to be thrown")
        } catch {
            XCTAssertEqual(error as? BTPaymentActionError, .clientTokenRequired)
        }
    }

    func testHandleNextAction_tokenizationKey_throwsClientTokenRequired() async {
        mockAPIClient = MockAPIClient(authorization: "development_tokenization_key")
        sut.apiClient = mockAPIClient

        do {
            _ = try await sut.handleNextAction()
            XCTFail("Expected clientTokenRequired to be thrown")
        } catch {
            XCTAssertEqual(error as? BTPaymentActionError, .clientTokenRequired)
        }
    }

    // MARK: - Request Posting

    func testSubmitForPaymentAction_postsToGraphQLAPI() async throws {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "data": [
                "setPaymentActionPaymentMethod": [
                    "paymentAction": [
                        "id": "payment-action-id",
                        "status": "READY_FOR_CONFIRMATION"
                    ]
                ] as [String: Any]
            ]
        ])

        let request = MockPaymentActionRequest()
        _ = try await sut.submitForPaymentAction(request)

        XCTAssertEqual(mockAPIClient.lastPOSTAPIClientHTTPType, .graphQLAPI)

        let body = try SetPaymentActionPaymentMethodGraphQLBody(request: request)
        let expectedDictionary = try! body.toDictionary()

        guard let lastPostParameters = mockAPIClient.lastPOSTParameters else {
            XCTFail("Expected POST parameters")
            return
        }
        XCTAssertEqual(lastPostParameters as NSObject, expectedDictionary as NSObject)
        XCTAssertEqual(
            (lastPostParameters["query"] as? String)?.contains("mutation SetPaymentActionPaymentMethod"),
            true
        )
    }

    // MARK: - Status -> Result Mapping (async/await API)

    func testSubmitForPaymentAction_requiresPaymentMethod_returnsPaymentMethodRequiredResult() async throws {
        stubResponse(id: "payment-action-id", status: "REQUIRES_PAYMENT_METHOD")
  
        let result = try await sut.submitForPaymentAction(MockPaymentActionRequest())
 
        XCTAssertEqual(result.type, .paymentMethodRequired)
        XCTAssertEqual(result.id, "payment-action-id")
        XCTAssertFalse(result is BTServerActionRequiredResult)
    }

    func testSubmitForPaymentAction_readyForConfirmation_returnsServerActionRequiredConfirm() async throws {
        stubResponse(id: "payment-action-id", status: "READY_FOR_CONFIRMATION")

        let result = try await sut.submitForPaymentAction(MockPaymentActionRequest())

        XCTAssertEqual(result.type, .serverActionRequired)
        XCTAssertEqual((result as? BTServerActionRequiredResult)?.serverAction, .confirm)
        XCTAssertEqual(result.id, "payment-action-id")
    }

    func testSubmitForPaymentAction_requiresCapture_returnsServerActionRequiredCapture() async throws {
        stubResponse(id: "payment-action-id", status: "REQUIRES_CAPTURE")

        let result = try await sut.submitForPaymentAction(MockPaymentActionRequest())

        XCTAssertEqual(result.type, .serverActionRequired)
        XCTAssertEqual((result as? BTServerActionRequiredResult)?.serverAction, .capture)
        XCTAssertEqual(result.id, "payment-action-id")
    }

    func testSubmitForPaymentAction_requiresCustomerAction_returnsCustomerActionRequiredResult() async throws {
        stubResponse(id: "payment-action-id", status: "REQUIRES_CUSTOMER_ACTION")

        let result = try await sut.submitForPaymentAction(MockPaymentActionRequest())

        XCTAssertEqual(result.type, .customerActionRequired)
        XCTAssertEqual(result.id, "payment-action-id")
        XCTAssertFalse(result is BTServerActionRequiredResult)
    }

    func testSubmitForPaymentAction_processing_pollsUntilSettledAndReturnsFinalResult() async throws {
        mockAPIClient.cannedResponseBodies = [
            BTJSON(value: [
                "data": [
                    "setPaymentActionPaymentMethod": [
                        "paymentAction": ["id": "payment-action-id", "status": "PROCESSING"] as [String: Any]
                    ] as [String: Any]
                ]
            ]),
            BTJSON(value: [
                "data": ["paymentAction": ["id": "payment-action-id", "status": "SUCCEEDED"] as [String: Any]]
            ])
        ]

        let result = try await sut.submitForPaymentAction(MockPaymentActionRequest())

        XCTAssertEqual(result.type, .completed)
        XCTAssertEqual(result.id, "payment-action-id")
    }

    func testSubmitForPaymentAction_threeDSecureRequired_drivesDeviceDataCollectionAndReturnsFinalResult() async throws {
        sut.cardinalSession = MockCardinalSession()
        mockAPIClient.cannedResponseBodies = [
            BTJSON(value: [
                "data": [
                    "setPaymentActionPaymentMethod": [
                        "paymentAction": [
                            "id": "payment-action-id",
                            "status": "REQUIRES_CUSTOMER_ACTION",
                            "nextAction": [
                                "__typename": "PaymentActionThreeDSecureInitiationAction",
                                "bin": "401288"
                            ] as [String: Any]
                        ] as [String: Any]
                    ] as [String: Any]
                ]
            ]),
            BTJSON(value: [
                "data": [
                    "signalCustomerActionComplete": [
                        "paymentAction": ["id": "payment-action-id", "status": "READY_FOR_CONFIRMATION"] as [String: Any]
                    ] as [String: Any]
                ]
            ])
        ]

        let result = try await sut.submitForPaymentAction(MockPaymentActionRequest())

        XCTAssertEqual((result as? BTServerActionRequiredResult)?.serverAction, .confirm)
        XCTAssertEqual(mockAPIClient.postedAnalyticsEvents, [
            BTPaymentActionAnalytics.setPaymentActionPaymentMethodStarted,
            BTPaymentActionAnalytics.setPaymentActionPaymentMethodSucceeded,
            BTPaymentActionAnalytics.verifyStarted,
            BTPaymentActionAnalytics.deviceDataCollectionStarted,
            BTPaymentActionAnalytics.deviceDataCollectionSucceeded,
            BTPaymentActionAnalytics.verifySucceeded
        ])
    }

    func testSubmitForPaymentAction_whileAnotherCallInFlight_throwsAlreadyInProgress() async {
        sut.isHandlingNextAction = true

        do {
            _ = try await sut.submitForPaymentAction(MockPaymentActionRequest())
            XCTFail("Expected submitForPaymentActionAlreadyInProgress to be thrown")
        } catch {
            XCTAssertEqual(error as? BTPaymentActionError, .submitForPaymentActionAlreadyInProgress)
        }
    }

    func testSubmitForPaymentAction_afterCompleting_clearsInFlightFlag() async throws {
        stubResponse(id: "payment-action-id", status: "SUCCEEDED")

        _ = try await sut.submitForPaymentAction(MockPaymentActionRequest())

        XCTAssertFalse(sut.isHandlingNextAction)
    }

    func testSubmitForPaymentAction_succeeded_returnsCompletedResult() async throws {
        stubResponse(id: "payment-action-id", status: "SUCCEEDED")

        let result = try await sut.submitForPaymentAction(MockPaymentActionRequest())

        XCTAssertEqual(result.type, .completed)
        XCTAssertEqual(result.id, "payment-action-id")
        XCTAssertFalse(result is BTServerActionRequiredResult)
    }

    func testSubmitForPaymentAction_canceled_returnsCanceledResult() async throws {
        stubResponse(id: "payment-action-id", status: "CANCELLED")

        let result = try await sut.submitForPaymentAction(MockPaymentActionRequest())

        XCTAssertEqual(result.type, .canceled)
        XCTAssertEqual(result.id, "payment-action-id")
    }

    func testSubmitForPaymentAction_expired_returnsExpiredResult() async throws {
        stubResponse(id: "payment-action-id", status: "EXPIRED")

        let result = try await sut.submitForPaymentAction(MockPaymentActionRequest())

        XCTAssertEqual(result.type, .expired)
        XCTAssertEqual(result.id, "payment-action-id")
    }

    func testSubmitForPaymentAction_unknownServerStatus_returnsUnrecognizedResult() async throws {
        stubResponse(id: "payment-action-id", status: "SOME_NEW_SERVER_STATUS")

        let result = try await sut.submitForPaymentAction(MockPaymentActionRequest())

        XCTAssertEqual(result.type, .unrecognized)
        XCTAssertEqual(result.id, "payment-action-id")
        XCTAssertFalse(result is BTServerActionRequiredResult)
    }
    
    // MARK: - Missing / Empty Fields

    func testSubmitForPaymentAction_missingID_throwsMissingID() async {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "data": [
                "setPaymentActionPaymentMethod": [
                    "paymentAction": [
                        "status": "READY_FOR_CONFIRMATION"
                    ]
                ] as [String: Any]
            ]
        ])

        do {
            _ = try await sut.submitForPaymentAction(MockPaymentActionRequest())
            XCTFail("Expected missingID error to be thrown")
        } catch let error as BTPaymentActionError {
            XCTAssertEqual(error, .missingID)
        } catch {
            XCTFail("Expected BTPaymentActionError.missingID, got \(error)")
        }
    }

    func testSubmitForPaymentAction_emptyID_throwsMissingID() async {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "data": [
                "setPaymentActionPaymentMethod": [
                    "paymentAction": [
                        "id": "",
                        "status": "READY_FOR_CONFIRMATION"
                    ]
                ] as [String: Any]
            ]
        ])

        do {
            _ = try await sut.submitForPaymentAction(MockPaymentActionRequest())
            XCTFail("Expected missingID error to be thrown")
        } catch let error as BTPaymentActionError {
            XCTAssertEqual(error, .missingID)
        } catch {
            XCTFail("Expected BTPaymentActionError.missingID, got \(error)")
        }
    }

    func testSubmitForPaymentAction_missingStatus_throwsMissingStatus() async {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "data": [
                "setPaymentActionPaymentMethod": [
                    "paymentAction": [
                        "id": "payment-action-id"
                    ]
                ] as [String: Any]
            ]
        ])

        do {
            _ = try await sut.submitForPaymentAction(MockPaymentActionRequest())
            XCTFail("Expected missingStatus error to be thrown")
        } catch let error as BTPaymentActionError {
            XCTAssertEqual(error, .missingStatus)
        } catch {
            XCTFail("Expected BTPaymentActionError.missingStatus, got \(error)")
        }
    }

    func testSubmitForPaymentAction_emptyStatus_throwsMissingStatus() async {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "data": [
                "setPaymentActionPaymentMethod": [
                    "paymentAction": [
                        "id": "payment-action-id",
                        "status": ""
                    ]
                ] as [String: Any]
            ]
        ])

        do {
            _ = try await sut.submitForPaymentAction(MockPaymentActionRequest())
            XCTFail("Expected missingStatus error to be thrown")
        } catch let error as BTPaymentActionError {
            XCTAssertEqual(error, .missingStatus)
        } catch {
            XCTFail("Expected BTPaymentActionError.missingStatus, got \(error)")
        }
    }

    func testSubmitForPaymentAction_missingDataEnvelope_throwsMissingID() async {
        // No "data" key at all in the response
        mockAPIClient.cannedResponseBody = BTJSON(value: [:] as [String: Any])

        do {
            _ = try await sut.submitForPaymentAction(MockPaymentActionRequest())
            XCTFail("Expected missingID error to be thrown")
        } catch let error as BTPaymentActionError {
            XCTAssertEqual(error, .missingID)
        } catch {
            XCTFail("Expected BTPaymentActionError.missingID, got \(error)")
        }
    }

    // MARK: - paymentMethodParameters() Failures

    func testSubmitForPaymentAction_baseClassDoesNotOverrideParameters_throwsMissingParameters() async {
        // Using BTPaymentActionRequest directly (no subclass override) should throw .missingParameters
        // before any network call is made.
        let request = BTPaymentActionRequest()

        do {
            _ = try await sut.submitForPaymentAction(request)
            XCTFail("Expected missingParameters error to be thrown")
        } catch let error as BTPaymentActionError {
            XCTAssertEqual(error, .missingParameters)
        } catch {
            XCTFail("Expected BTPaymentActionError.missingParameters, got \(error)")
        }
    }

    func testSubmitForPaymentAction_paymentMethodParametersThrows_propagatesError() async {
        let mockError = NSError(domain: "TestErrorDomain", code: 42, userInfo: nil)

        let request = MockPaymentActionRequest()
        request.stubbedError = mockError

        do {
            _ = try await sut.submitForPaymentAction(request)
            XCTFail("Expected error to be thrown")
        } catch {
            XCTAssertEqual(error as NSError, mockError)
        }
    }

    // MARK: - Network Error Propagation

    func testSubmitForPaymentAction_networkError_propagatesError() async {
        let mockError = NSError(domain: "TestErrorDomain", code: 1, userInfo: nil)
        mockAPIClient.cannedResponseError = mockError

        do {
            _ = try await sut.submitForPaymentAction(MockPaymentActionRequest())
            XCTFail("Expected error to be thrown")
        } catch {
            XCTAssertEqual(error as NSError, mockError)
        }
    }

    // MARK: - Completion Block API

    func testSubmitForPaymentAction_completion_success_returnsResult() {
        stubResponse(id: "payment-action-id", status: "SUCCEEDED")

        let expectation = expectation(description: "Completion called")

        sut.submitForPaymentAction(MockPaymentActionRequest()) { result, error in
            XCTAssertNil(error)
            XCTAssertEqual(result?.type, .completed)
            XCTAssertEqual(result?.id, "payment-action-id")
            expectation.fulfill()
        }

        waitForExpectations(timeout: 5)
    }

    func testSubmitForPaymentAction_completion_failure_returnsError() {
        let mockError = NSError(domain: "TestErrorDomain", code: 1, userInfo: nil)
        mockAPIClient.cannedResponseError = mockError

        let expectation = expectation(description: "Completion called")

        sut.submitForPaymentAction(MockPaymentActionRequest()) { result, error in
            XCTAssertNil(result)
            XCTAssertEqual(error as? NSError, mockError)
            expectation.fulfill()
        }

        waitForExpectations(timeout: 5)
    }

    // MARK: - internal setPaymentActionPaymentMethod

    func testSetPaymentActionPaymentMethod_returnsFullResult() async throws {
        stubResponse(id: "payment-action-id", status: "SUCCEEDED")

        let request = MockPaymentActionRequest()
        let body = try SetPaymentActionPaymentMethodGraphQLBody(request: request)
        let result = try await sut.setPaymentActionPaymentMethod(body)

        XCTAssertEqual(result.id, "payment-action-id")
        XCTAssertEqual(result.status, .succeeded)
    }

    // MARK: - internal result(from:) mapping

    func testResultFrom_requiresPaymentMethod_mapsToPaymentMethodRequired() {
        let paymentAction = BTPaymentAction(id: "payment-action-id", status: .requiresPaymentMethod)
        let result = sut.result(from: paymentAction)

        XCTAssertEqual(result.type, .paymentMethodRequired)
        XCTAssertEqual(result.id, "payment-action-id")
        XCTAssertFalse(result is BTServerActionRequiredResult)
    }

    func testResultFrom_readyForConfirmation_mapsToServerActionRequiredConfirm() {
        let paymentAction = BTPaymentAction(id: "payment-action-id", status: .readyForConfirmation)
        let result = sut.result(from: paymentAction)

        XCTAssertEqual(result.type, .serverActionRequired)
        XCTAssertEqual((result as? BTServerActionRequiredResult)?.serverAction, .confirm)
    }

    func testResultFrom_requiresCapture_mapsToServerActionRequiredCapture() {
        let paymentAction = BTPaymentAction(id: "payment-action-id", status: .requiresCapture)
        let result = sut.result(from: paymentAction)

        XCTAssertEqual(result.type, .serverActionRequired)
        XCTAssertEqual((result as? BTServerActionRequiredResult)?.serverAction, .capture)
    }

    func testResultFrom_requiresCustomerAction_mapsToCustomerActionRequired() {
        let paymentAction = BTPaymentAction(id: "payment-action-id", status: .requiresCustomerAction)
        let result = sut.result(from: paymentAction)

        XCTAssertEqual(result.type, .customerActionRequired)
        XCTAssertFalse(result is BTServerActionRequiredResult)
    }

    func testResultFrom_processing_mapsToProcessing() {
        let paymentAction = BTPaymentAction(id: "payment-action-id", status: .processing)
        let result = sut.result(from: paymentAction)

        XCTAssertEqual(result.type, .processing)
        XCTAssertFalse(result is BTServerActionRequiredResult)
    }

    func testResultFrom_succeeded_mapsToCompleted() {
        let paymentAction = BTPaymentAction(id: "payment-action-id", status: .succeeded)
        let result = sut.result(from: paymentAction)

        XCTAssertEqual(result.type, .completed)
        XCTAssertFalse(result is BTServerActionRequiredResult)
    }

    func testResultFrom_canceled_mapsToCanceled() {
        let paymentAction = BTPaymentAction(id: "payment-action-id", status: .canceled)
        let result = sut.result(from: paymentAction)

        XCTAssertEqual(result.type, .canceled)
    }

    func testResultFrom_expired_mapsToExpired() {
        let paymentAction = BTPaymentAction(id: "payment-action-id", status: .expired)
        let result = sut.result(from: paymentAction)

        XCTAssertEqual(result.type, .expired)
    }

    func testResultFrom_unknownStatus_mapsToUnrecognized() {
        let paymentAction = BTPaymentAction(id: "payment-action-id", status: .unknown)
        let result = sut.result(from: paymentAction)

        XCTAssertEqual(result.type, .unrecognized)
        XCTAssertFalse(result is BTServerActionRequiredResult)
    }
    
    // MARK: - internal getPaymentAction

    func testGetPaymentAction_postsToGraphQLAPI_withNoIDArgument() async throws {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "data": [
                "paymentAction": [
                    "id": "payment-action-id",
                    "status": "REQUIRES_CUSTOMER_ACTION"
                ] as [String: Any]
            ]
        ])

        let result = try await sut.getPaymentAction()

        XCTAssertEqual(mockAPIClient.lastPOSTAPIClientHTTPType, .graphQLAPI)
        XCTAssertEqual(result.id, "payment-action-id")
        XCTAssertEqual(result.status, .requiresCustomerAction)
    }

    func testGetPaymentAction_parsesNextAction() async throws {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "data": [
                "paymentAction": [
                    "id": "payment-action-id",
                    "status": "REQUIRES_CUSTOMER_ACTION",
                    "nextAction": [
                        "__typename": "PaymentActionThreeDSecureInitiationAction",
                        "bin": "401288"
                    ] as [String: Any]
                ] as [String: Any]
            ]
        ])

        let result = try await sut.getPaymentAction()

        XCTAssertEqual(
            result.nextAction,
            .threeDSecureAuthentication(BTPaymentActionThreeDSecureAuthenticationNextAction(bin: "401288"))
        )
    }

    func testGetPaymentAction_missingID_throwsMissingID() async {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "data": [
                "paymentAction": ["status": "REQUIRES_CUSTOMER_ACTION"] as [String: Any]
            ]
        ])

        do {
            _ = try await sut.getPaymentAction()
            XCTFail("Expected missingID error to be thrown")
        } catch let error as BTPaymentActionError {
            XCTAssertEqual(error, .missingID)
        } catch {
            XCTFail("Expected BTPaymentActionError.missingID, got \(error)")
        }
    }

    func testGetPaymentAction_networkError_propagatesError() async {
        let mockError = NSError(domain: "TestErrorDomain", code: 1, userInfo: nil)
        mockAPIClient.cannedResponseError = mockError

        do {
            _ = try await sut.getPaymentAction()
            XCTFail("Expected error to be thrown")
        } catch {
            XCTAssertEqual(error as NSError, mockError)
        }
    }

    // MARK: - internal signalCustomerActionComplete

    func testSignalCustomerActionComplete_postsToGraphQLAPI() async throws {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "data": [
                "signalCustomerActionComplete": [
                    "paymentAction": [
                        "id": "payment-action-id",
                        "status": "REQUIRES_CUSTOMER_ACTION",
                        "nextAction": [
                            "__typename": "PaymentActionThreeDSecureChallengeAction",
                            "acsUrl": "https://acs.example.com",
                            "challengePayload": "payload-data"
                        ] as [String: Any]
                    ] as [String: Any]
                ] as [String: Any]
            ]
        ])

        let completedAction = BTCustomerCompletedAction.deviceDataCollection(dfReferenceID: "df-reference-id")
        let result = try await sut.signalCustomerActionComplete(completedAction)

        XCTAssertEqual(mockAPIClient.lastPOSTAPIClientHTTPType, .graphQLAPI)
        XCTAssertEqual(result.id, "payment-action-id")
        XCTAssertEqual(result.status, .requiresCustomerAction)
        XCTAssertEqual(
            result.nextAction,
            .threeDSecureChallenge(
                BTPaymentActionThreeDSecureChallengeNextAction(
                    acsURL: URL(string: "https://acs.example.com")!,
                    challengePayload: "payload-data",
                    mpiTransactionID: nil
                )
            )
        )
    }

    func testSignalCustomerActionComplete_readyForConfirmation_clearsNextAction() async throws {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "data": [
                "signalCustomerActionComplete": [
                    "paymentAction": [
                        "id": "payment-action-id",
                        "status": "READY_FOR_CONFIRMATION"
                    ] as [String: Any]
                ] as [String: Any]
            ]
        ])

        let completedAction = BTCustomerCompletedAction.challenge(cardinalAuthenticationJWT: "jwt-value")
        let result = try await sut.signalCustomerActionComplete(completedAction)

        XCTAssertEqual(result.status, .readyForConfirmation)
        XCTAssertNil(result.nextAction)
    }

    func testSignalCustomerActionComplete_missingStatus_throwsMissingStatus() async {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "data": [
                "signalCustomerActionComplete": [
                    "paymentAction": ["id": "payment-action-id"] as [String: Any]
                ] as [String: Any]
            ]
        ])

        do {
            _ = try await sut.signalCustomerActionComplete(.challenge(cardinalAuthenticationJWT: "jwt-value"))
            XCTFail("Expected missingStatus error to be thrown")
        } catch let error as BTPaymentActionError {
            XCTAssertEqual(error, .missingStatus)
        } catch {
            XCTFail("Expected BTPaymentActionError.missingStatus, got \(error)")
        }
    }

    func testSignalCustomerActionComplete_networkError_propagatesError() async {
        let mockError = NSError(domain: "TestErrorDomain", code: 1, userInfo: nil)
        mockAPIClient.cannedResponseError = mockError

        do {
            _ = try await sut.signalCustomerActionComplete(.challenge(cardinalAuthenticationJWT: "jwt-value"))
            XCTFail("Expected error to be thrown")
        } catch {
            XCTAssertEqual(error as NSError, mockError)
        }

    }

    // MARK: - handleNextAction

    func testHandleNextAction_merchantNotConfiguredForThreeDSecure_nonCustomerActionFlowSucceeds() async throws {
        // Simulates a merchant who isn't enrolled in 3DS at all: no Cardinal authentication JWT in
        // their configuration. Since the Payment Action never reaches requires_customer_action with a
        // 3DS nextAction, the CardinalMobile wrapper should never be constructed, and this must not fail.
        mockAPIClient.cannedConfigurationResponseBody = BTJSON(value: [:] as [String: Any])
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "data": ["paymentAction": ["id": "payment-action-id", "status": "READY_FOR_CONFIRMATION"] as [String: Any]]
        ])

        let result = try await sut.handleNextAction()

        XCTAssertEqual(result.type, .serverActionRequired)
        XCTAssertEqual((result as? BTServerActionRequiredResult)?.serverAction, .confirm)
        XCTAssertTrue(mockAPIClient.postedAnalyticsEvents.isEmpty, "No 3DS analytics should fire when 3DS is never engaged")
    }

    func testHandleNextAction_requiresCustomerAction_unrecognizedNextAction_returnsCustomerActionRequired() async throws {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "data": [
                "paymentAction": [
                    "id": "payment-action-id",
                    "status": "REQUIRES_CUSTOMER_ACTION",
                    "nextAction": ["__typename": "PaymentActionRedirectUrl"] as [String: Any]
                ] as [String: Any]
            ]
        ])

        let result = try await sut.handleNextAction()

        XCTAssertEqual(result.type, .customerActionRequired)
        XCTAssertEqual(result.id, "payment-action-id")
    }

    func testHandleNextAction_requiresCustomerAction_threeDSecureAuthentication_drivesDDCAndContinues() async throws {
        let mockCardinalSession = MockCardinalSession()
        sut.cardinalSession = mockCardinalSession

        mockAPIClient.cannedResponseBodies = [
            BTJSON(value: [
                "data": [
                    "paymentAction": [
                        "id": "payment-action-id",
                        "status": "REQUIRES_CUSTOMER_ACTION",
                        "nextAction": [
                            "__typename": "PaymentActionThreeDSecureInitiationAction",
                            "bin": "401288"
                        ] as [String: Any]
                    ] as [String: Any]
                ]
            ]),
            BTJSON(value: [
                "data": [
                    "signalCustomerActionComplete": [
                        "paymentAction": ["id": "payment-action-id", "status": "READY_FOR_CONFIRMATION"] as [String: Any]
                    ] as [String: Any]
                ]
            ])
        ]

        let result = try await sut.handleNextAction()

        XCTAssertEqual(result.type, .serverActionRequired)
        XCTAssertEqual((result as? BTServerActionRequiredResult)?.serverAction, .confirm)
        XCTAssertEqual(mockAPIClient.postedAnalyticsEvents, [
            BTPaymentActionAnalytics.verifyStarted,
            BTPaymentActionAnalytics.deviceDataCollectionStarted,
            BTPaymentActionAnalytics.deviceDataCollectionSucceeded,
            BTPaymentActionAnalytics.verifySucceeded
        ])
    }

    func testHandleNextAction_customThreeDSecureLaunchOptions_appliedToCardinalSession() async throws {
        let options = BTPaymentActionThreeDSecureOptions()
        options.uiType = .native

        let client = BTPaymentActionsClient(authorization: authorization, threeDSecureLaunchOptions: options)
        client.apiClient = mockAPIClient
        let mockCardinalSession = MockCardinalSession()
        client.cardinalSession = mockCardinalSession

        mockAPIClient.cannedResponseBodies = [
            BTJSON(value: [
                "data": [
                    "paymentAction": [
                        "id": "payment-action-id",
                        "status": "REQUIRES_CUSTOMER_ACTION",
                        "nextAction": [
                            "__typename": "PaymentActionThreeDSecureInitiationAction",
                            "bin": "401288"
                        ] as [String: Any]
                    ] as [String: Any]
                ]
            ]),
            BTJSON(value: [
                "data": [
                    "signalCustomerActionComplete": [
                        "paymentAction": ["id": "payment-action-id", "status": "READY_FOR_CONFIRMATION"] as [String: Any]
                    ] as [String: Any]
                ]
            ])
        ]

        _ = try await client.handleNextAction()

        let cardinalConfiguration = try XCTUnwrap(mockCardinalSession.capturedConfiguration)
        XCTAssertEqual(cardinalConfiguration.uiType, .native)
    }

    func testHandleNextAction_requiresCustomerAction_threeDSecureChallengeAbandoned_returnsThreeDSecureCanceled() async throws {
        let mockCardinalSession = MockCardinalSession()
        mockCardinalSession.actionCodeToDeliver = .cancel
        sut.cardinalSession = mockCardinalSession

        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "data": [
                "paymentAction": [
                    "id": "payment-action-id",
                    "status": "REQUIRES_CUSTOMER_ACTION",
                    "nextAction": [
                        "__typename": "PaymentActionThreeDSecureChallengeAction",
                        "acsUrl": "https://acs.example.com",
                        "challengePayload": "payload-data",
                        "mpiTransactionId": "mpi-1"
                    ] as [String: Any]
                ] as [String: Any]
            ]
        ])

        let result = try await sut.handleNextAction()

        XCTAssertEqual(result.type, .threeDSecureCanceled)
        XCTAssertEqual(result.id, "payment-action-id")
        XCTAssertEqual(mockAPIClient.postedAnalyticsEvents, [
            BTPaymentActionAnalytics.verifyStarted,
            BTPaymentActionAnalytics.verifyCanceled
        ])
    }

    func testHandleNextAction_requiresCustomerAction_threeDSecureChallengeTimedOut_firesVerifyFailedNotCanceled() async throws {
        let mockCardinalSession = MockCardinalSession()
        mockCardinalSession.actionCodeToDeliver = .timeout
        sut.cardinalSession = mockCardinalSession

        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "data": [
                "paymentAction": [
                    "id": "payment-action-id",
                    "status": "REQUIRES_CUSTOMER_ACTION",
                    "nextAction": [
                        "__typename": "PaymentActionThreeDSecureChallengeAction",
                        "acsUrl": "https://acs.example.com",
                        "challengePayload": "payload-data",
                        "mpiTransactionId": "mpi-1"
                    ] as [String: Any]
                ] as [String: Any]
            ]
        ])

        let result = try await sut.handleNextAction()

        XCTAssertEqual(result.type, .threeDSecureCanceled)
        XCTAssertEqual(mockAPIClient.postedAnalyticsEvents, [
            BTPaymentActionAnalytics.verifyStarted,
            BTPaymentActionAnalytics.verifyFailed
        ])
        XCTAssertEqual(
            mockAPIClient.postedErrorDescription,
            BTPaymentActionError.cardinalChallengeTimedOut.localizedDescription
        )
    }

    func testHandleNextAction_requiresCustomerAction_threeDSecureChallengeSucceeded_firesChallengeAndVerifySucceeded() async throws {
        let mockCardinalSession = MockCardinalSession()
        mockCardinalSession.actionCodeToDeliver = .success
        sut.cardinalSession = mockCardinalSession

        mockAPIClient.cannedResponseBodies = [
            BTJSON(value: [
                "data": [
                    "paymentAction": [
                        "id": "payment-action-id",
                        "status": "REQUIRES_CUSTOMER_ACTION",
                        "nextAction": [
                            "__typename": "PaymentActionThreeDSecureChallengeAction",
                            "acsUrl": "https://acs.example.com",
                            "challengePayload": "payload-data",
                            "mpiTransactionId": "mpi-1"
                        ] as [String: Any]
                    ] as [String: Any]
                ]
            ]),
            BTJSON(value: [
                "data": [
                    "signalCustomerActionComplete": [
                        "paymentAction": ["id": "payment-action-id", "status": "SUCCEEDED"] as [String: Any]
                    ] as [String: Any]
                ]
            ])
        ]

        let result = try await sut.handleNextAction()

        XCTAssertEqual(result.type, .completed)
        XCTAssertEqual(mockAPIClient.postedAnalyticsEvents, [
            BTPaymentActionAnalytics.verifyStarted,
            BTPaymentActionAnalytics.challengeSucceeded,
            BTPaymentActionAnalytics.verifySucceeded
        ])
    }

    func testHandleNextAction_requiresCustomerAction_threeDSecureChallengeFailure_firesChallengeFailedButStillAdvances() async throws {
        let mockCardinalSession = MockCardinalSession()
        mockCardinalSession.actionCodeToDeliver = .failure
        sut.cardinalSession = mockCardinalSession

        mockAPIClient.cannedResponseBodies = [
            BTJSON(value: [
                "data": [
                    "paymentAction": [
                        "id": "payment-action-id",
                        "status": "REQUIRES_CUSTOMER_ACTION",
                        "nextAction": [
                            "__typename": "PaymentActionThreeDSecureChallengeAction",
                            "acsUrl": "https://acs.example.com",
                            "challengePayload": "payload-data",
                            "mpiTransactionId": "mpi-1"
                        ] as [String: Any]
                    ] as [String: Any]
                ]
            ]),
            BTJSON(value: [
                "data": [
                    "signalCustomerActionComplete": [
                        "paymentAction": ["id": "payment-action-id", "status": "SUCCEEDED"] as [String: Any]
                    ] as [String: Any]
                ]
            ])
        ]

        let result = try await sut.handleNextAction()

        // A Cardinal-reported `.failure` still signals the server with a JWT — the server makes the
        // final liability-shift call — so the overall drive loop still advances/succeeds even though
        // `challengeFailed` fires for analytics.
        XCTAssertEqual(result.type, .completed)
        XCTAssertEqual(mockAPIClient.postedAnalyticsEvents, [
            BTPaymentActionAnalytics.verifyStarted,
            BTPaymentActionAnalytics.challengeFailed,
            BTPaymentActionAnalytics.verifySucceeded
        ])
    }

    func testHandleNextAction_requiresCustomerAction_threeDSecureChallengeError_firesChallengeFailedAndVerifyFailed() async throws {
        let mockCardinalSession = MockCardinalSession()
        mockCardinalSession.actionCodeToDeliver = .error
        sut.cardinalSession = mockCardinalSession

        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "data": [
                "paymentAction": [
                    "id": "payment-action-id",
                    "status": "REQUIRES_CUSTOMER_ACTION",
                    "nextAction": [
                        "__typename": "PaymentActionThreeDSecureChallengeAction",
                        "acsUrl": "https://acs.example.com",
                        "challengePayload": "payload-data",
                        "mpiTransactionId": "mpi-1"
                    ] as [String: Any]
                ] as [String: Any]
            ]
        ])

        do {
            _ = try await sut.handleNextAction()
            XCTFail("Expected cardinalChallengeFailed to be thrown")
        } catch {
            XCTAssertEqual(error as? BTPaymentActionError, .cardinalChallengeFailed)
        }

        XCTAssertEqual(mockAPIClient.postedAnalyticsEvents, [
            BTPaymentActionAnalytics.verifyStarted,
            BTPaymentActionAnalytics.challengeFailed,
            BTPaymentActionAnalytics.verifyFailed
        ])
    }

    func testHandleNextAction_deviceDataRequestedAgain_capTrips_returnsCustomerActionRequiredAndFiresVerifyFailed() async throws {
        let mockCardinalSession = MockCardinalSession()
        sut.cardinalSession = mockCardinalSession

        let repeatedDeviceDataAction: [String: Any] = [
            "id": "payment-action-id",
            "status": "REQUIRES_CUSTOMER_ACTION",
            "nextAction": [
                "__typename": "PaymentActionThreeDSecureInitiationAction",
                "bin": "401288"
            ] as [String: Any]
        ]

        mockAPIClient.cannedResponseBodies = [
            BTJSON(value: ["data": ["paymentAction": repeatedDeviceDataAction]]),
            // The server asks for device data collection a second time after it was signaled.
            BTJSON(value: ["data": ["signalCustomerActionComplete": ["paymentAction": repeatedDeviceDataAction]]])
        ]

        let result = try await sut.handleNextAction()

        XCTAssertEqual(result.type, .customerActionRequired)
        // Device data collection ran only once, and no event fires for the capped repeat.
        XCTAssertEqual(mockAPIClient.postedAnalyticsEvents, [
            BTPaymentActionAnalytics.verifyStarted,
            BTPaymentActionAnalytics.deviceDataCollectionStarted,
            BTPaymentActionAnalytics.deviceDataCollectionSucceeded,
            BTPaymentActionAnalytics.verifyFailed
        ])
        XCTAssertEqual(
            mockAPIClient.postedErrorDescription,
            NextActionHandler.stepRepeatedDescription
        )
    }

    func testHandleNextAction_threeDSecureChallengeMissingMPITransactionID_throwsWithoutCallingCardinal() async throws {
        let mockCardinalSession = MockCardinalSession()
        mockCardinalSession.actionCodeToDeliver = .success
        sut.cardinalSession = mockCardinalSession

        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "data": [
                "paymentAction": [
                    "id": "payment-action-id",
                    "status": "REQUIRES_CUSTOMER_ACTION",
                    "nextAction": [
                        "__typename": "PaymentActionThreeDSecureChallengeAction",
                        "acsUrl": "https://acs.example.com",
                        "challengePayload": "payload-data"
                    ] as [String: Any]
                ] as [String: Any]
            ]
        ])

        do {
            _ = try await sut.handleNextAction()
            XCTFail("Expected missingMPITransactionID to be thrown")
        } catch {
            XCTAssertEqual(error as? BTPaymentActionError, .missingMPITransactionID)
        }

        XCTAssertEqual(mockCardinalSession.continueWithCallCount, 0)
    }

    // `deviceDataCollectionFailed` can only be exercised by forcing the provider into an already-in-progress state
    // directly — `collectDeviceData()`'s other failure mode (`cardinalSetupValidationFailed`) isn't
    // reachable from `MockCardinalSession`, matching the same documented limitation as the provider's
    // own unit tests.
    @MainActor
    func testResolveCustomerAction_threeDSecureAuthenticationAlreadyInProgress_firesDdcFailed() async throws {
        let provider = try await sut.makeThreeDSecureProvider()
        provider.state = .collectingDeviceData

        do {
            _ = try await sut.resolveCustomerAction(
                .threeDSecureAuthentication(BTPaymentActionThreeDSecureAuthenticationNextAction(bin: "401288")),
                using: provider
            )
            XCTFail("Expected cardinalInteractionAlreadyInProgress to be thrown")
        } catch {
            XCTAssertEqual(error as? BTPaymentActionError, .cardinalInteractionAlreadyInProgress)
        }

        XCTAssertEqual(mockAPIClient.postedAnalyticsEvents, [
            BTPaymentActionAnalytics.deviceDataCollectionStarted,
            BTPaymentActionAnalytics.deviceDataCollectionFailed
        ])
    }

    func testHandleNextAction_readyForConfirmation_returnsServerActionRequiredConfirm() async throws {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "data": ["paymentAction": ["id": "payment-action-id", "status": "READY_FOR_CONFIRMATION"] as [String: Any]]
        ])

        let result = try await sut.handleNextAction()

        let serverActionResult = try XCTUnwrap(result as? BTServerActionRequiredResult)
        XCTAssertEqual(serverActionResult.serverAction, .confirm)
    }

    func testHandleNextAction_succeeded_returnsCompletedResult() async throws {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "data": ["paymentAction": ["id": "payment-action-id", "status": "SUCCEEDED"] as [String: Any]]
        ])

        let result = try await sut.handleNextAction()

        XCTAssertEqual(result.type, .completed)
    }

    func testHandleNextAction_networkError_propagatesError() async {
        let mockError = NSError(domain: "TestErrorDomain", code: 1, userInfo: nil)
        mockAPIClient.cannedResponseError = mockError

        do {
            _ = try await sut.handleNextAction()
            XCTFail("Expected error to be thrown")
        } catch {
            XCTAssertEqual(error as NSError, mockError)
        }
    }

    @MainActor
    func testHandleNextAction_calledWhileInFlight_throwsAlreadyInProgress() async {
        sut.isHandlingNextAction = true

        do {
            _ = try await sut.handleNextAction()
            XCTFail("Expected handleNextActionAlreadyInProgress error to be thrown")
        } catch let error as BTPaymentActionError {
            XCTAssertEqual(error, .handleNextActionAlreadyInProgress)
        } catch {
            XCTFail("Expected BTPaymentActionError.handleNextActionAlreadyInProgress, got \(error)")
        }
    }

    func testHandleNextAction_afterPreviousCallCompletes_doesNotThrowAlreadyInProgress() async throws {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "data": ["paymentAction": ["id": "payment-action-id", "status": "SUCCEEDED"] as [String: Any]]
        ])

        _ = try await sut.handleNextAction()
        let result = try await sut.handleNextAction()

        XCTAssertEqual(result.type, .completed)
    }

    func testHandleNextAction_completion_success_returnsResult() {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "data": ["paymentAction": ["id": "payment-action-id", "status": "SUCCEEDED"] as [String: Any]]
        ])

        let expectation = expectation(description: "Completion called")

        sut.handleNextAction { result, error in
            XCTAssertNil(error)
            XCTAssertEqual(result?.type, .completed)
            expectation.fulfill()
        }

        waitForExpectations(timeout: 5)
    }

    func testHandleNextAction_completion_failure_returnsError() {
        let mockError = NSError(domain: "TestErrorDomain", code: 1, userInfo: nil)
        mockAPIClient.cannedResponseError = mockError

        let expectation = expectation(description: "Completion called")

        sut.handleNextAction { result, error in
            XCTAssertNil(result)
            XCTAssertEqual(error as? NSError, mockError)
            expectation.fulfill()
        }

        waitForExpectations(timeout: 5)
    }

    // MARK: - Helpers

    private func stubResponse(id: String, status: String) {
        mockAPIClient.cannedResponseBody = BTJSON(value: [
            "data": [
                "setPaymentActionPaymentMethod": [
                    "paymentAction": [
                        "id": id,
                        "status": status
                    ]
                ] as [String: Any]
            ]
        ])
    }
}
