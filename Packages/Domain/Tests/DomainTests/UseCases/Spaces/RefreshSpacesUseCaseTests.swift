// Copyright (c) 2026 AeroSpaceBar by Ronen Druker.

import Domain
import Nimble
import XCTest

@MainActor
final class RefreshSpacesUseCaseTests: XCTestCase {
    func testExecuteRequestsGatewayRefresh() async {
        // Given a gateway and use case
        let gateway = MockSpacesGateway()
        let useCase = RefreshSpacesUseCase(spacesGateway: gateway)

        // When executing the use case
        await useCase.execute()

        // Then the gateway is asked to refresh spaces
        expect(gateway.refreshSpacesCallCount) == 1
    }
}
