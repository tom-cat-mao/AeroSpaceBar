// Copyright (c) 2026 AeroSpaceBar by Ronen Druker.

@testable import Domain
import Nimble
@testable import Presentation
import XCTest

/// Tests per-display workspace filtering derived from the shared SpacesViewModel.
@MainActor
extension SpacesViewModelTests {
    func testSpacesForDisplayFiltersByMonitorAndKeepsVisibleEmptySpaces() {
        guard let mockSpacesGateway, let viewModel else {
            XCTFail("ViewModel and gateway should be initialized")
            return
        }

        let window = Domain.Window(id: 10, title: "shell", appName: "Terminal", isFocused: false, workspace: "3")
        let testSpaces = [
            Space(id: "1", windows: [], monitorAppKitScreenID: 1, isVisible: true),
            Space(id: "2", windows: [], monitorAppKitScreenID: 1, isVisible: false),
            Space(id: "3", windows: [window], monitorAppKitScreenID: 1, isVisible: false),
            Space(id: "4", windows: [], monitorAppKitScreenID: 2, isVisible: true),
            Space(id: "5", isFocused: true, windows: [], monitorAppKitScreenID: 2, isVisible: false)
        ]
        mockSpacesGateway.setSpaces(testSpaces)
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))

        // Then each display shows only its mapped workspaces
        expect(viewModel.spaces(forAppKitScreenID: 1).map(\.id).sorted()) == ["1", "3"]
        expect(viewModel.spaces(forAppKitScreenID: 2).map(\.id).sorted()) == ["4", "5"]

        // And the visible empty workspace is kept even with showEmptySpaces disabled
        expect(viewModel.showEmptySpaces) == false
        expect(viewModel.spaces(forAppKitScreenID: 1).first(where: { $0.id == "1" })?.isVisible) == true
        expect(viewModel.spaces(forAppKitScreenID: 2).first(where: { $0.id == "4" })?.isVisible) == true
    }

    func testSpacesForDisplayMirrorsAllSpacesWhenMonitorMappingIsMissing() {
        guard let mockSpacesGateway, let viewModel else {
            XCTFail("ViewModel and gateway should be initialized")
            return
        }

        let testSpaces = [
            Space(id: "1", isFocused: true, windows: []),
            Space(id: "2", windows: [])
        ]
        mockSpacesGateway.setSpaces(testSpaces)
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))

        // Then every display mirrors the shared filtered list
        expect(viewModel.spaces(forAppKitScreenID: 1).map(\.id).sorted()) == viewModel.spaces.map(\.id).sorted()
        expect(viewModel.spaces(forAppKitScreenID: 2).map(\.id).sorted()) == viewModel.spaces.map(\.id).sorted()
    }

    func testSpacesForDisplayTracksHotPlugMonitorMappingChanges() {
        guard let mockSpacesGateway, let viewModel else {
            XCTFail("ViewModel and gateway should be initialized")
            return
        }

        let window = Domain.Window(id: 11, title: "Desktop", appName: "Finder", isFocused: false, workspace: "2")
        mockSpacesGateway.setSpaces([
            Space(id: "1", windows: [window], monitorAppKitScreenID: 1, isVisible: true),
            Space(id: "2", windows: [window], monitorAppKitScreenID: 2, isVisible: true)
        ])
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))

        expect(viewModel.spaces(forAppKitScreenID: 1).map(\.id)) == ["1"]
        expect(viewModel.spaces(forAppKitScreenID: 2).map(\.id)) == ["2"]

        // When a display hotplug/rearrangement changes the reported screen numbers
        mockSpacesGateway.setSpaces([
            Space(id: "1", windows: [window], monitorAppKitScreenID: 2, isVisible: true),
            Space(id: "2", windows: [window], monitorAppKitScreenID: 1, isVisible: true)
        ])
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))

        expect(viewModel.spaces(forAppKitScreenID: 1).map(\.id)) == ["2"]
        expect(viewModel.spaces(forAppKitScreenID: 2).map(\.id)) == ["1"]
    }

    func testHiddenSpaceIsExcludedFromDisplaySpaces() {
        guard let mockSpacesGateway, let mockConfigurationGateway, let viewModel else {
            XCTFail("ViewModel and gateway should be initialized")
            return
        }

        mockSpacesGateway.setSpaces([
            Space(id: "1", windows: [], monitorAppKitScreenID: 1, isVisible: true),
            Space(id: "2", windows: [], monitorAppKitScreenID: 1, isVisible: true)
        ])
        mockConfigurationGateway.setHiddenSpaces(["1"])
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))

        expect(viewModel.spaces(forAppKitScreenID: 1).map(\.id)) == ["2"]
    }
}
