# Menu Bar Manager

## What this is

A native macOS menu-bar utility inspired by Bartender. It uses a variable-width status item to create a managed group of other status items, and Accessibility APIs to list and activate hidden items from a dropdown.

## Commands

- Build: `swift build --product MenuBarManager`
- Package: `sh Scripts/build-app.sh`
- Open: `open Package.swift` in Xcode

## Architecture

- `Sources/MenuBarManager/StatusBarController.swift`: creates the manager handle and variable-width managed zone.
- `Sources/MenuBarManager/MenuBarExtrasController.swift`: reads hidden items through Accessibility and shows them in a dropdown.
- `Sources/MenuBarManager/App.swift`: AppKit lifecycle, popover, and SwiftUI instructions.

## Gotchas

- Selection is done with Command-drag: place icons to the left of the manager handle to include them in the hidden group.
- Keep the separator length bounded to the screen width and reapply it after display changes.
- The app is menu-bar-only and does not appear in the Dock.
