// Copyright (c) 2026 AeroSpaceBar by Ronen Druker.

import Combine
@testable import Data
@testable import Domain
import Nimble
import XCTest

@MainActor
final class WorkspaceMetadataRepositoryTests: XCTestCase {
    func testFetchSpacesDecodesMonitorAndVisibilityMetadata() async throws {
        // Given a CLI that supports the metadata format query
        let client = WorkspaceMetadataStubCLIClient(mode: .metadata)
        let repository = makeRepository(client: client)
        var emittedSpaces: [[Space]] = []
        var cancellables: Set<AnyCancellable> = []
        repository.spacesWithWindowsPublisher
            .dropFirst()
            .sink { emittedSpaces.append($0) }
            .store(in: &cancellables)

        // When refreshing spaces
        await repository.updateSpacesData()
        await Task.yield()

        // Then monitor and visibility fields are decoded
        let spaces = try XCTUnwrap(emittedSpaces.last)
        let visible = try XCTUnwrap(spaces.first(where: { $0.id == "1" }))
        let hidden = try XCTUnwrap(spaces.first(where: { $0.id == "2" }))
        expect(visible.monitorAppKitScreenID) == 2
        expect(visible.isVisible) == true
        expect(hidden.monitorAppKitScreenID) == 2
        expect(hidden.isVisible) == false
        expect(client.commands.contains { arguments in
            arguments.first == "list-workspaces" && arguments.contains("--format")
        }) == true
    }

    func testFetchSpacesFallsBackToLegacyQueryWhenFormatCommandFails() async throws {
        // Given a CLI that rejects the metadata format query
        let client = WorkspaceMetadataStubCLIClient(mode: .commandFailure)
        let repository = makeRepository(client: client)
        var emittedSpaces: [[Space]] = []
        var cancellables: Set<AnyCancellable> = []
        repository.spacesWithWindowsPublisher
            .dropFirst()
            .sink { emittedSpaces.append($0) }
            .store(in: &cancellables)

        // When refreshing spaces
        await repository.updateSpacesData()
        await Task.yield()

        // Then the legacy query is used and workspaces remain valid without metadata
        let spaces = try XCTUnwrap(emittedSpaces.last)
        expect(spaces.map(\.id).sorted()) == ["1", "2"]
        expect(spaces.allSatisfy { $0.monitorAppKitScreenID == nil }) == true
        expect(spaces.allSatisfy { !$0.isVisible }) == true
        expect(client.commands.contains(["list-workspaces", "--all", "--json"])) == true
    }

    func testFetchSpacesFallsBackToLegacyQueryWhenFormatJSONIsInvalid() async throws {
        // Given a CLI whose metadata format output cannot be decoded
        let client = WorkspaceMetadataStubCLIClient(mode: .invalidFormatJSON)
        let repository = makeRepository(client: client)
        var emittedSpaces: [[Space]] = []
        var cancellables: Set<AnyCancellable> = []
        repository.spacesWithWindowsPublisher
            .dropFirst()
            .sink { emittedSpaces.append($0) }
            .store(in: &cancellables)

        // When refreshing spaces
        await repository.updateSpacesData()
        await Task.yield()

        // Then decoding falls back to the legacy query
        let spaces = try XCTUnwrap(emittedSpaces.last)
        expect(spaces.map(\.id).sorted()) == ["1", "2"]
        expect(spaces.allSatisfy { $0.monitorAppKitScreenID == nil }) == true
        expect(client.commands.contains(["list-workspaces", "--all", "--json"])) == true
    }

    private func makeRepository(client: WorkspaceMetadataStubCLIClient) -> AeroSpaceRepository {
        let configGateway = MockConfigurationGateway()
        let runningAppChecker = MockRunningAppChecker()
        runningAppChecker.isRunningResult = true

        return AeroSpaceRepository(
            iconCache: MockIconCache(),
            getAeroSpacePathUseCase: GetAeroSpacePathUseCase(configurationGateway: configGateway),
            getAeroSpaceConfigPathUseCase: GetAeroSpaceConfigPathUseCase(configurationGateway: configGateway),
            getOptimizedPerformanceEnabledUseCase: GetOptimizedPerformanceEnabledUseCase(
                configurationGateway: configGateway
            ),
            getSpacesColorPropertiesUseCase: GetSpacesColorPropertiesUseCase(configurationGateway: configGateway),
            getAeroSpaceVersionUseCase: GetAeroSpaceVersionUseCase(configurationGateway: configGateway),
            eventMonitor: MockAeroSpaceEventMonitor(),
            cliFactory: WorkspaceMetadataStubCLIClientFactory(client: client),
            commandExecutor: MockCommandExecutor(),
            runningAppChecker: runningAppChecker,
            windowGeometryProvider: EmptyWindowGeometryProvider()
        )
    }
}

// MARK: - Test Doubles

private final class WorkspaceMetadataStubCLIClient: AeroSpaceCLIClientProtocol, @unchecked Sendable {
    enum Mode {
        case metadata
        case commandFailure
        case invalidFormatJSON
    }

    private let lock = NSLock()
    private let mode: Mode
    private var recordedCommands: [[String]] = []

    init(mode: Mode) {
        self.mode = mode
    }

    var commands: [[String]] {
        lock.withLock { recordedCommands }
    }

    func execute(arguments: [String]) throws -> Data {
        lock.withLock { recordedCommands.append(arguments) }

        if arguments.first == "list-workspaces", arguments.contains("--all") {
            if arguments.contains("--format") {
                switch mode {
                case .commandFailure:
                    throw AppError.commandExecutionError("Unsupported format query")
                case .invalidFormatJSON:
                    return Data("not-json".utf8)
                case .metadata:
                    return Data(
                        """
                        [
                          {
                            "workspace": "1",
                            "workspace-is-focused": true,
                            "workspace-is-visible": true,
                            "monitor-id": 1,
                            "monitor-appkit-nsscreen-screens-id": 2
                          },
                          {
                            "workspace": "2",
                            "workspace-is-focused": false,
                            "workspace-is-visible": false,
                            "monitor-id": 1,
                            "monitor-appkit-nsscreen-screens-id": 2
                          }
                        ]
                        """.utf8
                    )
                }
            }
            return Data(#"[{"workspace":"1"},{"workspace":"2"}]"#.utf8)
        }
        if arguments.first == "list-workspaces", arguments.contains("--focused") {
            return Data(#"[{"workspace":"1"}]"#.utf8)
        }
        return Data("[]".utf8)
    }
}

private final class WorkspaceMetadataStubCLIClientFactory: AeroSpaceCLIClientFactoryProtocol, @unchecked Sendable {
    private let client: WorkspaceMetadataStubCLIClient

    init(client: WorkspaceMetadataStubCLIClient) {
        self.client = client
    }

    func makeClient(executablePath _: String) -> AeroSpaceCLIClientProtocol {
        client
    }
}

private final class EmptyWindowGeometryProvider: WindowGeometryProviderProtocol, @unchecked Sendable {
    func frames(for _: [Int]) -> [Int: WindowFrame] {
        [:]
    }
}
