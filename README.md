# Menu Bar Manager

A native macOS menu-bar utility for hiding and showing a chosen group of menu-bar icons.

## Features

- Menu-bar-only macOS app powered by AppKit and SwiftUI.
- Clickable show/hide handle in the system menu bar.
- Managed zone: icons to the left of the handle are hidden when collapsed.
- Dropdown that lists hidden items and activates the one you choose.
- Command-drag instructions for choosing individual icons.
- Right-click popover with the current state and instructions.
- No helper process. Hiding icons needs no special permission; the dropdown needs Accessibility access to list and activate other apps' menu-bar items.

The app uses the same layout-based approach as lightweight menu-bar managers: a variable-width status item pushes the managed group off-screen when collapsed. Individual selection is done by arranging icons around the manager handle with Command-drag; macOS does not provide a general public API to reparent arbitrary third-party status items.

## Requirements

- macOS 13 or newer
- Swift 6 or Xcode with Swift Package Manager support

## Build and run

```sh
swift build --product MenuBarManager
sh Scripts/build-app.sh
open .build/MenuBarManager.app
```

The app bundle is written to `.build/MenuBarManager.app`.

## Usage

1. Launch the app and find its chevron handle in the top-right menu bar.
2. Hold Command and drag icons you want to manage to the left of the handle.
3. Click the handle to hide that group. Click it again to open the hidden items in a dropdown, and grant Accessibility access when asked.
4. Drag an icon to the right of the handle when it should remain visible.
5. Right-click the handle to reopen the instructions.

## Next milestones

1. Add launch-at-login support.
2. Add preferences for auto-hide and click behavior.
3. Add an always-hidden section.
4. Add saved layout profiles.
