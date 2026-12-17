// Copyright (c) 2026 AeroSpaceBar by Ronen Druker.

import Foundation

/// Use case for requesting a fresh spaces fetch.
///
/// This is used when an external system change, such as a display arrangement
/// change, requires AeroSpace workspace metadata to be reloaded.
@MainActor
public final class RefreshSpacesUseCase {
    /// The spaces gateway for data access.
    private let spacesGateway: SpacesGateway

    /// Initializes the use case with the specified gateway.
    /// - Parameter spacesGateway: The gateway for spaces data access
    public init(spacesGateway: SpacesGateway) {
        self.spacesGateway = spacesGateway
    }

    /// Requests a fresh fetch of spaces data.
    public func execute() async {
        await spacesGateway.refreshSpaces()
    }
}
