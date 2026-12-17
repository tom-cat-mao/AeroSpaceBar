// Copyright (c) 2026 AeroSpaceBar by Ronen Druker.

import Domain
import Nimble
@testable import Presentation
import XCTest

@MainActor
final class SpacesContainerViewTests: XCTestCase {
    func testPerSpaceSpacingUsesVisibleWorkspaceOnNonFocusedDisplay() {
        let visibleGeometry = GeometricProperties(cornerRadius: 12, borderWidth: 7)
        let focusedGeometry = GeometricProperties(cornerRadius: 8, borderWidth: 3)
        let view = makeView(spaces: [
            Space(id: "1", geometricProperties: focusedGeometry, isVisible: false),
            Space(id: "2", geometricProperties: visibleGeometry, isVisible: true)
        ])

        expect(view.spacingGeometricProperties) == visibleGeometry
    }

    func testPerSpaceSpacingFallsBackToFocusedWorkspaceWithoutVisibilityMetadata() {
        let focusedGeometry = GeometricProperties(cornerRadius: 8, borderWidth: 3)
        let view = makeView(spaces: [
            Space(id: "1", isFocused: true, geometricProperties: focusedGeometry),
            Space(id: "2")
        ])

        expect(view.spacingGeometricProperties) == focusedGeometry
    }

    private func makeView(spaces: [Space]) -> SpacesContainerView {
        SpacesContainerView(
            spaces: spaces,
            showWindowTitles: true,
            focusWindowOnClick: true,
            appearanceMode: .perSpace,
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
