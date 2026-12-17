// Copyright (c) 2026 AeroSpaceBar by Ronen Druker.

import Nimble
@testable import Presentation
import XCTest

@MainActor
final class ConnectedDisplayTests: XCTestCase {
    func testAppKitScreenIDIsOneBasedScreenIndex() {
        // NSScreen.screens is zero-based while AeroSpace reports a 1-based AppKit screen number
        expect(ConnectedDisplay.appKitScreenID(forScreenIndex: 0)) == 1
        expect(ConnectedDisplay.appKitScreenID(forScreenIndex: 1)) == 2
        expect(ConnectedDisplay.appKitScreenID(forScreenIndex: 4)) == 5
    }
}
