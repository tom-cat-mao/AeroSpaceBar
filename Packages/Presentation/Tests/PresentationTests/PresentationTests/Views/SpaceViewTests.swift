// Copyright (c) 2026 AeroSpaceBar by Ronen Druker.

import Domain
import Nimble
@testable import Presentation
import SwiftUI
import XCTest

@MainActor
final class SpaceViewTests: XCTestCase {
    func testVisibleWorkspaceIsHighlightedWithoutFocus() {
        // Given a visible but not focused empty workspace
        let view = makeSpaceView(space: Space(id: "1", monitorAppKitScreenID: 1, isVisible: true))

        // Then it is highlighted as the display's active workspace
        expect(view.isHighlighted) == true
    }

    func testFocusedWorkspaceRemainsHighlightedFallback() {
        // Given legacy data without visibility metadata
        let view = makeSpaceView(space: Space(id: "1", isFocused: true))

        // Then focus alone still highlights the space
        expect(view.isHighlighted) == true
    }

    func testInactiveEmptyWorkspaceIsNotHighlighted() {
        // Given an empty workspace that is neither focused nor visible
        let view = makeSpaceView(space: Space(id: "1", monitorAppKitScreenID: 1, isVisible: false))

        // Then it is not highlighted
        expect(view.isHighlighted) == false
    }

    private func makeSpaceView(space: Space) -> SpaceView {
        SpaceView(
            space: space,
            showWindowTitles: true,
            focusWindowOnClick: true,
            appearanceMode: .allSpaces,
            globalColorProperties: ConfigurationDefaults.spaceColorProperties,
            globalGeometricProperties: ConfigurationDefaults.spaceGeometricProperties,
            globalEffectProperties: ConfigurationDefaults.spaceEffectProperties,
            themeMode: .custom,
            themePresetColorProperties: .catppuccinMocha,
            themePresetGeometricProperties: ConfigurationDefaults.themePresetGeometricProperties,
            themePresetEffectProperties: ConfigurationDefaults.themePresetEffectProperties,
            onSwitchToSpace: { _, _ in },
            onSwitchToWindow: { _ in }
        )
    }
}
