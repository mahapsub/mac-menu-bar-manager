import AppKit
import SwiftUI

@main
@MainActor
struct MenuBarManagerApp {
    static func main() {
        let application = NSApplication.shared
        let delegate = AppDelegate()
        application.delegate = delegate
        application.setActivationPolicy(.accessory)
        application.run()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let statusBar = StatusBarController()
    private let menuBarExtras = MenuBarExtrasController()
    private let popover = NSPopover()

    func applicationDidFinishLaunching(_ notification: Notification) {
        menuBarExtras.attach(to: statusBar)
        statusBar.onItemsWillHide = { [weak self] in
            self?.menuBarExtras.captureVisibleItems()
        }
        statusBar.onHiddenItemsRequested = { [weak self] in
            self?.showHiddenItemsMenu()
        }
        statusBar.onSettingsRequested = { [weak self] in
            self?.showPopover()
        }

        popover.behavior = .transient
        popover.animates = true
        popover.contentSize = NSSize(width: 360, height: 390)
        popover.contentViewController = NSHostingController(
            rootView: MenuBarManagerView(statusBar: statusBar) { [weak self] in
                self?.popover.performClose(nil)
            }
        )
    }

    private func showPopover() {
        guard let button = statusBar.button else {
            return
        }

        if !popover.isShown {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.becomeKey()
        }
    }

    private func showHiddenItemsMenu() {
        menuBarExtras.showMenu(relativeTo: statusBar.button)
    }
}

struct MenuBarManagerView: View {
    @ObservedObject var statusBar: StatusBarController
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            stateSection
            Divider()
            setupSection
            Divider()
            footer
        }
        .frame(minWidth: 360, minHeight: 390)
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: "line.3.horizontal.decrease.circle.fill")
                .font(.title2)
                .foregroundStyle(.tint)

            VStack(alignment: .leading, spacing: 2) {
                Text("Menu Bar Manager")
                    .font(.headline)
                Text("Control the icons you keep in view")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button(action: close) {
                Image(systemName: "xmark")
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .help("Close")
        }
        .padding(16)
    }

    private var stateSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: statusBar.isCollapsed ? "list.bullet" : "eye.fill")
                    .foregroundStyle(statusBar.isCollapsed ? .orange : .green)

                VStack(alignment: .leading, spacing: 2) {
                    Text(statusBar.isCollapsed ? "Selected items are hidden" : "Selected items are visible")
                        .font(.subheadline.weight(.semibold))
                    Text(statusBar.isCollapsed
                        ? "The icons stay hidden and appear in a dropdown when you click the chevron."
                        : "The icons in the managed section are currently shown.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()
            }

            Button {
                if statusBar.isCollapsed {
                    statusBar.showHiddenItemsMenu()
                } else {
                    statusBar.hideSelectedItems()
                }
            } label: {
                Label(
                    statusBar.isCollapsed ? "Show hidden items in dropdown" : "Hide selected items",
                    systemImage: statusBar.isCollapsed ? "list.bullet" : "eye.slash"
                )
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(16)
    }

    private var setupSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Choose which icons are managed")
                .font(.subheadline.weight(.semibold))

            instruction(
                number: "1",
                title: "Hold Command",
                detail: "Command-drag a menu-bar icon to move it."
            )
            instruction(
                number: "2",
                title: "Place it left of this icon",
                detail: "Items on the left side are in the managed group."
            )
            instruction(
                number: "3",
                title: "Click the chevron",
                detail: "Click the Menu Bar Manager icon to hide the group and open it from a dropdown."
            )

            Text("Right-click the Menu Bar Manager icon to reopen these instructions. The first dropdown use requires Accessibility access so the app can read and activate other apps’ menu-bar items.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
    }

    private func instruction(number: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(number)
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 20, height: 20)
                .background(Circle().fill(Color.accentColor))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.shield")
                .foregroundStyle(.green)
            Text("Uses macOS status-bar layout. Accessibility access is only used to list and activate hidden items in the dropdown.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
    }
}
