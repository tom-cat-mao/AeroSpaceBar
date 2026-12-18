# Changelog

All notable changes to AeroSpaceBar will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- Show each display's own AeroSpace workspaces and highlight the visible workspace per display

### Changed

- Transitioned project to open source under AGPL v3 license
- Consolidated from multi-repo to single-repo architecture
- Disabled licensing/paywall - all features now freely available
- Updated Sparkle feed URL and release workflow for single-repo setup
- Migrated active distribution, Sparkle feed (`develop/appcast.xml`), release scripts, and workflows to `tom-cat-mao/AeroSpaceBar`
- Reset `appcast.xml` to an empty fork channel until the first fork release is published
- Added `--ad-hoc`, `--skip-appcast`, and `--skip-cask` release modes with explicit secret/tap validation, plus `Docs/fork.md`
- CI Release now always uses explicit ad-hoc signing without notarization; self-use distribution via Nix + Homebrew requires no Apple Developer account or Developer ID/notarization secrets, and the cask postflight removes quarantine
- Documented the difference between temporary Build artifacts and versioned Release assets

### Fixed

- Menu bar group sizes on macOS 27: system status items report only their glyph width, so adjacent
  items are now tiled to match the full-width buttons of third-party items


















## [1.1.2] - 2026-12-18

### Added

- bootstrap cask in empty homebrew-tap on release
- show workspaces per display and highlight visible workspace
- order workspace window icons clockwise
- show groups on selected displays and read status items from the active menu bar
- migrate to AeroSpace event subscription API
- added optional hidden spaces
- cover empty-space and last-window-closed edge cases
- added foreground group tint effect
- added a customizable quick hide keybind trigger
- added apple button background option
- added lemon-squeezy integration
- added software update
- added optional screen sharing permission handling
- added theme selection mode
- added toml config file instead of UserDefaults
- added per space visual configurable properties
- added app licensing
- added groups appearance gloabl and spaces modes
- added menu bar groups widget
- added option to show empty spaces
- added hide functionality to match system menu bar hidden state
- added hide spaces with global keybind
- added appearance settings

### Changed

- cover unsigned appcasts and clarify release modes
- migrate distribution, Sparkle feed, and release chain to tom-cat-mao fork
- bump version to 1.1.1
- share groups visibility checks and slide groups up when hidden
- bump version to 1.1.0
- bump version to 1.0.3
- bump version to 1.0.2
- bump version to 1.0.1
- bump version to 1.0.0-beta.15
- drop stale 1.0.0 appcast entry ahead of rebuild
- bump version to 1.0.0
- bump version to 1.0.0-beta.13
- updated README.md badges
- bump version to 1.0.0-beta.12
- bump version to 1.0.0-beta.11
- bump version to 1.0.0-beta.10
- bump version to 1.0.0-beta.9
- bump version to 1.0.0-beta.8
- bump version to 1.0.0-beta.7
- bump version to 1.0.0-beta.6
- bump version to 1.0.0-beta.5
- open source transition - single repo, disable paywall
- updated to xcode 26.3
- bump version to 1.0.0-beta.4
- bump version to 1.0.0-beta.3
- bump version to 1.0.0-beta.2
- add comprehensive test infrastructure and implementation
- removed license api key related logic
- license related types and clean code
- cleaned up IntoForm construction
- scrollable functionality from LazyVStackList
- replace DispatchQueue usage with modern Tasks
- consolidated group, window, and space logic
- changed project structure for better dependency management
- added confirmation promp to reset all settings
- code cleanup and re-org of presentation layer
- organized domain use cases
- improved presentation according to swiftui best practices

### Fixed

- retry transient Sparkle dependency downloads
- validate Sparkle fields without namespace prefixes
- resolve Sparkle tools before CI release preflight
- make CI release self-use ad-hoc
- finalize display test structure and empty tap initialization
- keep display test fixtures formatter-stable
- stabilize display tests and isolate Sparkle signing tests
- share CI git identity with nested tap repository
- make tap releases CI-safe and appcast publication atomic
- harden release chain preflight, signing, appcast, and regression tests
- finalize per-display styling and fork Sparkle identity
- treat fullscreen Spaces as a hidden menu bar on displays with a camera housing
- hide groups and backgrounds when the menu bar is hidden
- draw the Apple button on every display selected for spaces
- show the empty display selection hint as the Show Spaces On subtitle
- tile macOS 27 status item frames so group sizes match their buttons
- restore menu bar groups on macOS 27 via Accessibility status item detection
- push release tag with a PAT to satisfy repository rules
- derive release build number from released tags
- report expired signing certificates in release workflow
- detect Developer ID certificate when signing releases
- resolve Xcode icon and package dependency warnings
- break retain cycles in ViewModel and repository subscriptions
- restore menu bar click-through for Apple button and file menus
- align SpacesContainerView leading edge with wallpaper background
- animations not applied when apps updated
- incorrect groups hide condition
- replace ForEach group views with animated Canvas to fix vertical positioning bug
- homebrew tap missing permissions
- homebrew tap version update
- resolved settings layout issues with scrolling
- incorrect group indexing handling

### Performance

- replaced timer-based focus monitoring to apple event event

### Documentation

- record configured tap publishing credentials
- prefer CI releases over local uploads

### Other

- ci :: require macOS 26 for Icon Composer assets
- ci :: use Xcode 26.2 on macos-15 runners
- ci :: use macos-15 runners for build and release
- Update appcast for v1.1.1
- style :: apply SwiftFormat and SwiftLint autofixes
- Update appcast for v1.1.0
- Give CI apps a separate identity for privacy permissions
- Expose spaces view initializer for display-scoped state
- Add multi-monitor spaces and a downloadable CI test build
- Update appcast for v1.0.3
- Update appcast for v1.0.2
- Update appcast for v1.0.1
- Update appcast for v1.0.0-beta.15
- revert :: restore default token for release checkout
- Update appcast for v1.0.0
- Update appcast for v1.0.0-beta.13
- Update appcast for v1.0.0-beta.12
- Update appcast for v1.0.0-beta.11
- Update appcast for v1.0.0-beta.10
- Update appcast for v1.0.0-beta.9
- Update appcast for v1.0.0-beta.8
- Update appcast for v1.0.0-beta.7
- Update appcast for v1.0.0-beta.6
- Update appcast for v1.0.0-beta.5


## [1.1.1] - 2026-11-16

### Changed

- share groups visibility checks and slide groups up when hidden

### Fixed

- treat fullscreen Spaces as a hidden menu bar on displays with a camera housing
- hide groups and backgrounds when the menu bar is hidden

### Other

- style :: apply SwiftFormat and SwiftLint autofixes


## [1.1.0] - 2026-11-07

### Added

- show groups on selected displays and read status items from the active menu bar

### Fixed

- draw the Apple button on every display selected for spaces
- show the empty display selection hint as the Show Spaces On subtitle

### Other

- Give CI apps a separate identity for privacy permissions
- Expose spaces view initializer for display-scoped state
- Add multi-monitor spaces and a downloadable CI test build


## [1.0.3] - 2026-09-15

### Fixed

- tile macOS 27 status item frames so group sizes match their buttons


## [1.0.2] - 2026-09-15

### Fixed

- restore menu bar groups on macOS 27 via Accessibility status item detection


## [1.0.1] - 2026-09-15


## [1.0.0-beta.15] - 2026-09-04

### Added

- migrate to AeroSpace event subscription API
- added optional hidden spaces

### Changed

- drop stale 1.0.0 appcast entry ahead of rebuild
- bump version to 1.0.0

### Fixed

- push release tag with a PAT to satisfy repository rules
- derive release build number from released tags
- report expired signing certificates in release workflow
- detect Developer ID certificate when signing releases
- resolve Xcode icon and package dependency warnings
- break retain cycles in ViewModel and repository subscriptions

### Other

- revert :: restore default token for release checkout
- Update appcast for v1.0.0


## [1.0.0] - 2026-09-04

### Added

- migrate to AeroSpace event subscription API
- added optional hidden spaces

### Fixed

- report expired signing certificates in release workflow
- detect Developer ID certificate when signing releases
- resolve Xcode icon and package dependency warnings
- break retain cycles in ViewModel and repository subscriptions


## [1.0.0-beta.13] - 2026-04-15

### Added

- cover empty-space and last-window-closed edge cases

### Changed

- updated README.md badges


## [1.0.0-beta.12] - 2026-04-05

### Fixed

- restore menu bar click-through for Apple button and file menus


## [1.0.0-beta.11] - 2026-04-05

### Added

- added foreground group tint effect


## [1.0.0-beta.10] - 2026-03-27

### Fixed

- align SpacesContainerView leading edge with wallpaper background


## [1.0.0-beta.9] - 2026-03-12

### Fixed

- animations not applied when apps updated


## [1.0.0-beta.8] - 2026-03-11

### Fixed

- incorrect groups hide condition


## [1.0.0-beta.7] - 2026-03-11


## [1.0.0-beta.6] - 2026-03-11

### Added

- added a customizable quick hide keybind trigger
- added apple button background option

### Fixed

- replace ForEach group views with animated Canvas to fix vertical positioning bug


## [1.0.0-beta.5] - 2026-03-09

### Changed

- open source transition - single repo, disable paywall


## [1.0.0-beta.2] - 2026-02-17

### Added

- added lemon-squeezy integration
- added software update
- added optional screen sharing permission handling
- added theme selection mode
- added toml config file instead of UserDefaults
- added per space visual configurable properties
- added app licensing
- added groups appearance gloabl and spaces modes
- added menu bar groups widget
- added option to show empty spaces
- added hide functionality to match system menu bar hidden state
- added hide spaces with global keybind
- added appearance settings

### Changed

- add comprehensive test infrastructure and implementation
- removed license api key related logic
- license related types and clean code
- cleaned up IntoForm construction
- scrollable functionality from LazyVStackList
- replace DispatchQueue usage with modern Tasks
- consolidated group, window, and space logic
- changed project structure for better dependency management
- added confirmation promp to reset all settings
- code cleanup and re-org of presentation layer
- organized domain use cases
- improved presentation according to swiftui best practices

### Fixed

- resolved settings layout issues with scrolling
- incorrect group indexing handling

## [1.0.0-beta.3] - 2026-02-17

## [1.0.0-beta.4] - 2026-02-17
